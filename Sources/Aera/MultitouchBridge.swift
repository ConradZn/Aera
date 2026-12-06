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
///
/// IMPORTANT: All MTDeviceCreateList / MTDeviceStart / MTDeviceStop calls MUST run on
/// the main thread (`CFRunLoopGetMain()`), because Apple's MultitouchSupport registers
/// an internal hotplug CFRunLoopSource on the calling thread's current CFRunLoop.
/// Calling MTDeviceStart on an ephemeral GCD worker thread leaves a dangling
/// CFRunLoopSource that crashes inside `MTDeviceStop -> CFRunLoopSourceInvalidate`
/// on sleep/wake or manual refresh.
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

    // Main-thread owned device state
    private var attachedDevices: [MTDeviceRef] = []
    private var attachedDeviceIDs: Set<UInt64> = []
    private var wakeObserver: NSObjectProtocol?
    private var refreshTimer: Timer?
    private var isStopped = false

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

    private func runOnMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }

    func start() {
        guard isFrameworkLoaded else { return }
        isStopped = false

        os_unfair_lock_lock(&MultitouchBridgeCallbackRouter.lock)
        MultitouchBridgeCallbackRouter.current = self
        os_unfair_lock_unlock(&MultitouchBridgeCallbackRouter.lock)

        runOnMain { [weak self] in
            guard let self = self, !self.isStopped else { return }
            self.attachAllDevicesOnMain()

            // Reattach cleanly after macOS wake from sleep
            if self.wakeObserver == nil {
                self.wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                    forName: NSWorkspace.didWakeNotification,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        self?.reattachDevices()
                    }
                }
            }

            // Periodically detect external Magic Trackpad connect/disconnect on main runloop
            self.refreshTimer?.invalidate()
            self.refreshTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
                self?.syncDevicesIfChangedOnMain()
            }
        }
    }

    func stop() {
        isStopped = true

        os_unfair_lock_lock(&MultitouchBridgeCallbackRouter.lock)
        if MultitouchBridgeCallbackRouter.current === self {
            MultitouchBridgeCallbackRouter.current = nil
        }
        os_unfair_lock_unlock(&MultitouchBridgeCallbackRouter.lock)

        let cleanup = {
            self.refreshTimer?.invalidate()
            self.refreshTimer = nil

            if let obs = self.wakeObserver {
                NSWorkspace.shared.notificationCenter.removeObserver(obs)
                self.wakeObserver = nil
            }

            self.detachAllDevicesOnMain(deferRelease: false)
        }

        if Thread.isMainThread {
            cleanup()
        } else {
            DispatchQueue.main.sync(execute: cleanup)
        }
    }

    func reattachDevices() {
        guard isFrameworkLoaded else { return }

        os_unfair_lock_lock(&MultitouchBridgeCallbackRouter.lock)
        MultitouchBridgeCallbackRouter.current = self
        os_unfair_lock_unlock(&MultitouchBridgeCallbackRouter.lock)

        runOnMain { [weak self] in
            guard let self = self, !self.isStopped else { return }
            self.detachAllDevicesOnMain(deferRelease: true)
            self.attachAllDevicesOnMain()
        }
    }

    /// Enumerates devices on the main thread and IMMEDIATELY retains each MTDeviceRef
    /// while the backing CFArray is still alive, preventing use-after-free.
    /// Caller owns the returned +1 CF references and MUST release each one.
    private func enumerateRetainedDevicesOnMain() -> [(MTDeviceRef, UInt64)] {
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
            _ = Unmanaged<AnyObject>.fromOpaque(dev).retain()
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

    private func syncDevicesIfChangedOnMain() {
        guard !isStopped else { return }
        let current = enumerateRetainedDevicesOnMain()
        let currentIDs = Set(current.map { $0.1 })

        if currentIDs == attachedDeviceIDs {
            // Release temporary retained refs from enumeration
            for (dev, _) in current {
                Unmanaged<AnyObject>.fromOpaque(dev).release()
            }
            return
        }

        detachAllDevicesOnMain(deferRelease: true)
        attachRetainedDevicesOnMain(current)
    }

    private func attachAllDevicesOnMain() {
        let devices = enumerateRetainedDevicesOnMain()
        attachRetainedDevicesOnMain(devices)
    }

    /// Consumes the +1 retained `devices` array.
    private func attachRetainedDevicesOnMain(_ devices: [(MTDeviceRef, UInt64)]) {
        guard let register = fnRegisterCallback, let start = fnStart else {
            for (dev, _) in devices {
                Unmanaged<AnyObject>.fromOpaque(dev).release()
            }
            return
        }

        for (dev, devID) in devices {
            register(dev, mtContactCallback)
            start(dev, 0)
            attachedDevices.append(dev)
            attachedDeviceIDs.insert(devID)
        }
        onDeviceCountChanged(attachedDevices.count)
    }

    private func detachAllDevicesOnMain(deferRelease: Bool) {
        guard let unregister = fnUnregisterCallback, let stop = fnStop else { return }

        let devices = attachedDevices
        attachedDevices.removeAll()
        attachedDeviceIDs.removeAll()

        for dev in devices {
            unregister(dev, mtContactCallback)
            stop(dev)
        }

        if deferRelease && !devices.isEmpty {
            // Let MultitouchSupport's internal thread finish draining before releasing CF refs
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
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
