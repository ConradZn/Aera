import Foundation
import AppKit
import Darwin
import CMultitouch

/// Lightweight snapshot of one active finger contact from a trackpad frame.
struct TouchContact {
    let identifier: Int32
    let state: Int32
    let x: Float
    let y: Float
    let size: Float
    let majorAxis: Float

    /// True while finger is making (3 = MakeTouch) or maintaining (4 = Touching) capacitive contact.
    /// Transitions to false IMMEDIATELY on BreakTouch (5), LingerInRange (6), OutOfRange (7).
    var isTouching: Bool {
        state == 3 || state == 4
    }

    /// Ultra-conservative palm filter so non-Apple OpenCore I2C/PS2/RMI touchpads
    /// (ELAN, Synaptics, ALPS, Goodix) never have real finger touches falsely rejected.
    var isLikelyPalm: Bool {
        size > 12.0 || majorAxis > 65.0
    }
}

/// Bridges Apple's private MultitouchSupport.framework dynamically via dlopen.
/// Monitors all connected built-in and external Magic Trackpads and automatically
/// reattaches on sleep/wake and periodic device topology changes.
final class MultitouchBridge {
    typealias FrameHandler = (_ contacts: [TouchContact], _ timestamp: Double) -> Void

    private typealias MTDeviceCreateListFn = @convention(c) () -> Unmanaged<CFArray>?
    private typealias MTRegisterCallbackFn = @convention(c) (MTDeviceRef, MTContactCallbackFunction) -> Void
    private typealias MTUnregisterCallbackFn = @convention(c) (MTDeviceRef, MTContactCallbackFunction) -> Void
    private typealias MTDeviceStartFn = @convention(c) (MTDeviceRef, Int32) -> Void
    private typealias MTDeviceStopFn = @convention(c) (MTDeviceRef) -> Void
    private typealias MTDeviceGetIDFn = @convention(c) (MTDeviceRef, UnsafeMutablePointer<UInt64>) -> Int32

    private var frameworkHandle: UnsafeMutableRawPointer?
    private var fnCreateList: MTDeviceCreateListFn?
    private var fnRegisterCallback: MTRegisterCallbackFn?
    private var fnUnregisterCallback: MTUnregisterCallbackFn?
    private var fnStart: MTDeviceStartFn?
    private var fnStop: MTDeviceStopFn?
    private var fnGetDeviceID: MTDeviceGetIDFn?

    private var attachedDevices: [MTDeviceRef] = []
    private var attachedDeviceIDs: Set<UInt64> = []
    private let stateLock = NSLock()
    private let lifecycleQueue = DispatchQueue(label: "io.github.conradzn.aera.mt.lifecycle", qos: .userInitiated)
    private var wakeObserver: NSObjectProtocol?
    private var refreshTimer: DispatchSourceTimer?

    private let onFrame: FrameHandler
    private let onDeviceCountChanged: (Int) -> Void

    private(set) var isFrameworkLoaded: Bool = false

    init(onFrame: @escaping FrameHandler, onDeviceCountChanged: @escaping (Int) -> Void) {
        self.onFrame = onFrame
        self.onDeviceCountChanged = onDeviceCountChanged
        loadFramework()
    }

    deinit {
        stop()
        // Never dlclose MultitouchSupport.framework: Apple private frameworks register
        // background threads and CF/ObjC classes that must remain resident for process lifetime.
    }

    private func loadFramework() {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let handle = dlopen(path, RTLD_LAZY) else { return }
        frameworkHandle = handle

        guard
            let createSym = dlsym(handle, "MTDeviceCreateList"),
            let regSym = dlsym(handle, "MTRegisterContactFrameCallback"),
            let unregSym = dlsym(handle, "MTUnregisterContactFrameCallback"),
            let startSym = dlsym(handle, "MTDeviceStart"),
            let stopSym = dlsym(handle, "MTDeviceStop")
        else {
            return
        }

        fnCreateList = unsafeBitCast(createSym, to: MTDeviceCreateListFn.self)
        fnRegisterCallback = unsafeBitCast(regSym, to: MTRegisterCallbackFn.self)
        fnUnregisterCallback = unsafeBitCast(unregSym, to: MTUnregisterCallbackFn.self)
        fnStart = unsafeBitCast(startSym, to: MTDeviceStartFn.self)
        fnStop = unsafeBitCast(stopSym, to: MTDeviceStopFn.self)
        if let idSym = dlsym(handle, "MTDeviceGetDeviceID") {
            fnGetDeviceID = unsafeBitCast(idSym, to: MTDeviceGetIDFn.self)
        }
        isFrameworkLoaded = true
    }

    func start() {
        guard isFrameworkLoaded else { return }

        os_unfair_lock_lock(&MultitouchBridgeCallbackRouter.lock)
        MultitouchBridgeCallbackRouter.current = self
        os_unfair_lock_unlock(&MultitouchBridgeCallbackRouter.lock)

        lifecycleQueue.async { [weak self] in
            self?.attachAllDevicesOnQueue()
        }

        // Reattach cleanly after macOS wake from sleep
        if wakeObserver == nil {
            wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    self?.reattachDevices()
                }
            }
        }

        // Periodically detect external Magic Trackpad connect/disconnect
        refreshTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: lifecycleQueue)
        timer.schedule(deadline: .now() + 4.0, repeating: 4.0)
        timer.setEventHandler { [weak self] in
            self?.syncDevicesIfChangedOnQueue()
        }
        timer.resume()
        refreshTimer = timer
    }

    func stop() {
        refreshTimer?.cancel()
        refreshTimer = nil

        if let obs = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            wakeObserver = nil
        }

        os_unfair_lock_lock(&MultitouchBridgeCallbackRouter.lock)
        if MultitouchBridgeCallbackRouter.current === self {
            MultitouchBridgeCallbackRouter.current = nil
        }
        os_unfair_lock_unlock(&MultitouchBridgeCallbackRouter.lock)

        lifecycleQueue.sync {
            detachAllDevicesOnQueue(deferRelease: false)
        }
    }

    func reattachDevices() {
        guard isFrameworkLoaded else { return }
        os_unfair_lock_lock(&MultitouchBridgeCallbackRouter.lock)
        MultitouchBridgeCallbackRouter.current = self
        os_unfair_lock_unlock(&MultitouchBridgeCallbackRouter.lock)

        lifecycleQueue.async { [weak self] in
            guard let self = self else { return }
            self.detachAllDevicesOnQueue(deferRelease: true)
            self.attachAllDevicesOnQueue()
        }
    }

    private func enumerateDevices() -> [(MTDeviceRef, UInt64)] {
        guard let createList = fnCreateList,
              let cfArray = createList()?.takeRetainedValue() else {
            return []
        }
        let count = CFArrayGetCount(cfArray)
        var result: [(MTDeviceRef, UInt64)] = []
        result.reserveCapacity(count)
        for i in 0..<count {
            guard let raw = CFArrayGetValueAtIndex(cfArray, i) else { continue }
            let dev = UnsafeMutableRawPointer(mutating: raw)
            var devID: UInt64 = UInt64(UInt(bitPattern: dev))
            if let getID = fnGetDeviceID {
                var hwID: UInt64 = 0
                if getID(dev, &hwID) == 0 && hwID != 0 {
                    devID = hwID
                }
            }
            result.append((dev, devID))
        }
        return result
    }

    private func syncDevicesIfChangedOnQueue() {
        let current = enumerateDevices()
        let currentIDs = Set(current.map { $0.1 })

        stateLock.lock()
        let changed = currentIDs != attachedDeviceIDs
        stateLock.unlock()

        if changed {
            detachAllDevicesOnQueue(deferRelease: true)
            attachAllDevicesOnQueue()
        }
    }

    private func attachAllDevicesOnQueue() {
        guard let register = fnRegisterCallback, let start = fnStart else { return }
        let devices = enumerateDevices()

        stateLock.lock()
        for (dev, devID) in devices {
            // Retain CFTypeRef device while attached
            _ = Unmanaged<AnyObject>.fromOpaque(dev).retain()
            register(dev, mtContactCallback)
            start(dev, 0)
            attachedDevices.append(dev)
            attachedDeviceIDs.insert(devID)
        }
        let total = attachedDevices.count
        stateLock.unlock()

        onDeviceCountChanged(total)
    }

    private func detachAllDevicesOnQueue(deferRelease: Bool) {
        guard let unregister = fnUnregisterCallback, let stop = fnStop else { return }

        stateLock.lock()
        let devices = attachedDevices
        attachedDevices.removeAll()
        attachedDeviceIDs.removeAll()
        stateLock.unlock()

        for dev in devices {
            unregister(dev, mtContactCallback)
            stop(dev)
        }

        if deferRelease && !devices.isEmpty {
            // Let MultitouchSupport's internal thread finish draining before releasing CF refs
            lifecycleQueue.asyncAfter(deadline: .now() + 0.35) {
                for dev in devices {
                    Unmanaged<AnyObject>.fromOpaque(dev).release()
                }
            }
        } else {
            for dev in devices {
                Unmanaged<AnyObject>.fromOpaque(dev).release()
            }
        }
        onDeviceCountChanged(0)
    }

    fileprivate func handleRawFrame(touches: UnsafeMutablePointer<MTTouch>?, count: Int32, timestamp: Double) {
        var contacts: [TouchContact] = []
        if let ptr = touches, count > 0 {
            let n = Int(count)
            contacts.reserveCapacity(n)
            for i in 0..<n {
                let t = ptr[i]
                let contact = TouchContact(
                    identifier: t.identifier,
                    state: t.state,
                    x: t.normalized.position.x,
                    y: t.normalized.position.y,
                    size: t.size,
                    majorAxis: t.majorAxis
                )
                if contact.isTouching && !contact.isLikelyPalm {
                    contacts.append(contact)
                }
            }
        }
        onFrame(contacts, timestamp)
    }
}

private let mtContactCallback: MTContactCallbackFunction = { _, touches, numTouches, timestamp, _ in
    os_unfair_lock_lock(&MultitouchBridgeCallbackRouter.lock)
    let bridge = MultitouchBridgeCallbackRouter.current
    os_unfair_lock_unlock(&MultitouchBridgeCallbackRouter.lock)
    bridge?.handleRawFrame(touches: touches, count: numTouches, timestamp: timestamp)
    return 0
}

/// Separate holder avoids Swift static property access inside C convention closure issues.
private enum MultitouchBridgeCallbackRouter {
    static var lock = os_unfair_lock()
    static weak var current: MultitouchBridge?
}
