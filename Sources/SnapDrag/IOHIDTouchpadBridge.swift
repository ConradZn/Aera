import Foundation
import IOKit
import IOKit.hid
import QuartzCore

/// Fallback / companion touch backend using macOS public IOHIDManager for Digitizer Touchpads
/// (HID Usage Page 0x0D = Digitizer, Usage 0x05 = Touch Pad).
///
/// This enables zero-delay Double-Tap-to-Drag on non-Apple / OpenCore touchpads that do NOT
/// attach to AppleMultitouchDevice (e.g. generic USB/Bluetooth Windows Precision Touchpads,
/// raw HID I2C touchpads, or legacy Hackintosh kexts without VoodooInput).
final class IOHIDTouchpadBridge {
    typealias FrameHandler = (_ contacts: [TouchContact], _ timestamp: Double) -> Void

    private struct MutableContact {
        var identifier: Int32 = 0
        var tipSwitch: Bool = false
        var x: Float = 0.5
        var y: Float = 0.5
        var hasX: Bool = false
        var hasY: Bool = false
    }

    private var manager: IOHIDManager?
    private let lock = NSLock()
    private var activeDevices: Set<UnsafeMutableRawPointer> = []
    private var contactsByKey: [Int32: MutableContact] = [:]
    private var currentContactID: Int32 = 0

    private let onFrame: FrameHandler
    private let onDeviceCountChanged: (Int) -> Void

    init(onFrame: @escaping FrameHandler, onDeviceCountChanged: @escaping (Int) -> Void) {
        self.onFrame = onFrame
        self.onDeviceCountChanged = onDeviceCountChanged
    }

    deinit {
        stop()
    }

    func start() {
        guard manager == nil else { return }

        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

        // Match standard HID Precision Touchpads (Digitizer / TouchPad) and Multi-Touch Digitizers
        let matchTouchPad: [String: Any] = [
            kIOHIDDeviceUsagePageKey as String: kHIDPage_Digitizer,
            kIOHIDDeviceUsageKey as String: kHIDUsage_Dig_TouchPad
        ]
        let matchDigitizer: [String: Any] = [
            kIOHIDDeviceUsagePageKey as String: kHIDPage_Digitizer,
            kIOHIDDeviceUsageKey as String: kHIDUsage_Dig_TouchScreen
        ]

        IOHIDManagerSetDeviceMatchingMultiple(mgr, [matchTouchPad, matchDigitizer] as CFArray)

        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(mgr, iohidDeviceMatchedCallback, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(mgr, iohidDeviceRemovedCallback, ctx)
        IOHIDManagerRegisterInputValueCallback(mgr, iohidInputValueCallback, ctx)

        IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let status = IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        if status == kIOReturnSuccess {
            manager = mgr
        } else {
            IOHIDManagerUnscheduleFromRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        }
    }

    func stop() {
        guard let mgr = manager else { return }
        IOHIDManagerUnscheduleFromRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = nil

        lock.lock()
        activeDevices.removeAll()
        contactsByKey.removeAll()
        lock.unlock()
        onDeviceCountChanged(0)
    }

    fileprivate func handleDeviceMatched(_ device: IOHIDDevice) {
        // Ignore Apple's native / VoodooInput Magic Trackpad 2 devices already handled by MultitouchSupport
        if let product = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String,
           product.localizedCaseInsensitiveContains("Magic Trackpad") ||
           product.localizedCaseInsensitiveContains("Apple Internal") {
            return
        }

        // Ignore raw VoodooI2C / VoodooPS2 / VoodooRMI parent HID devices when they are paired
        // with VoodooInput (which already exposes a full AppleMultitouchDevice via MultitouchSupport).
        if let transport = IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String,
           transport.caseInsensitiveCompare("I2C") == .orderedSame {
            if let voodooSupported = IOHIDDeviceGetProperty(device, "VoodooI2CServices Supported" as CFString) as? Bool,
               voodooSupported {
                return
            }
        }

        let ptr = Unmanaged.passUnretained(device).toOpaque()
        lock.lock()
        activeDevices.insert(ptr)
        let count = activeDevices.count
        lock.unlock()
        onDeviceCountChanged(count)
    }

    fileprivate func handleDeviceRemoved(_ device: IOHIDDevice) {
        let ptr = Unmanaged.passUnretained(device).toOpaque()
        lock.lock()
        let removed = activeDevices.remove(ptr) != nil
        let count = activeDevices.count
        if removed && count == 0 {
            contactsByKey.removeAll()
        }
        lock.unlock()
        if removed {
            onDeviceCountChanged(count)
        }
    }

    fileprivate func handleInputValue(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        let device = IOHIDElementGetDevice(element)
        let ptr = Unmanaged.passUnretained(device).toOpaque()

        lock.lock()
        guard activeDevices.contains(ptr) else {
            lock.unlock()
            return
        }

        let page = IOHIDElementGetUsagePage(element)
        let usage = IOHIDElementGetUsage(element)
        let intVal = IOHIDValueGetIntegerValue(value)

        var shouldEmitFrame = false

        if page == kHIDPage_Digitizer {
            switch usage {
            case UInt32(kHIDUsage_Dig_ContactIdentifier):
                currentContactID = Int32(intVal)
                if contactsByKey[currentContactID] == nil {
                    contactsByKey[currentContactID] = MutableContact(identifier: currentContactID)
                }
            case UInt32(kHIDUsage_Dig_TipSwitch):
                var c = contactsByKey[currentContactID] ?? MutableContact(identifier: currentContactID)
                c.tipSwitch = (intVal != 0)
                contactsByKey[currentContactID] = c
                shouldEmitFrame = true
            case UInt32(kHIDUsage_Dig_ContactCount):
                if intVal == 0 {
                    contactsByKey.removeAll()
                }
                shouldEmitFrame = true
            default:
                break
            }
        } else if page == kHIDPage_GenericDesktop {
            let minVal = Double(IOHIDElementGetLogicalMin(element))
            let maxVal = Double(IOHIDElementGetLogicalMax(element))
            let span = max(maxVal - minVal, 1.0)
            let normalized = Float((Double(intVal) - minVal) / span)

            switch usage {
            case UInt32(kHIDUsage_GD_X):
                var c = contactsByKey[currentContactID] ?? MutableContact(identifier: currentContactID)
                c.x = normalized
                c.hasX = true
                contactsByKey[currentContactID] = c
                shouldEmitFrame = true
            case UInt32(kHIDUsage_GD_Y):
                var c = contactsByKey[currentContactID] ?? MutableContact(identifier: currentContactID)
                c.y = 1.0 - normalized
                c.hasY = true
                contactsByKey[currentContactID] = c
                shouldEmitFrame = true
            default:
                break
            }
        }

        var snapshot: [TouchContact] = []
        if shouldEmitFrame {
            // Prune lifted contacts
            contactsByKey = contactsByKey.filter { $0.value.tipSwitch }
            snapshot = contactsByKey.values.map { c in
                TouchContact(
                    identifier: c.identifier + 1000,
                    state: 5, // Touching
                    x: c.x,
                    y: c.y,
                    size: 1.0,
                    majorAxis: 8.0
                )
            }
        }
        lock.unlock()

        if shouldEmitFrame {
            onFrame(snapshot, CACurrentMediaTime())
        }
    }
}

private let iohidDeviceMatchedCallback: IOHIDDeviceCallback = { context, _, _, device in
    guard let context = context else { return }
    let bridge = Unmanaged<IOHIDTouchpadBridge>.fromOpaque(context).takeUnretainedValue()
    bridge.handleDeviceMatched(device)
}

private let iohidDeviceRemovedCallback: IOHIDDeviceCallback = { context, _, _, device in
    guard let context = context else { return }
    let bridge = Unmanaged<IOHIDTouchpadBridge>.fromOpaque(context).takeUnretainedValue()
    bridge.handleDeviceRemoved(device)
}

private let iohidInputValueCallback: IOHIDValueCallback = { context, _, _, value in
    guard let context = context else { return }
    let bridge = Unmanaged<IOHIDTouchpadBridge>.fromOpaque(context).takeUnretainedValue()
    bridge.handleInputValue(value)
}
