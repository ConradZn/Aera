import Foundation
import IOKit
import IOKit.hid
import QuartzCore

/// Universal HID Digitizer touch backend using macOS public IOHIDManager.
/// Inspects ALL connected HID devices (including composite I2C/USB/Bluetooth touchpads
/// that also advertise Mouse or Keyboard primary usages alongside Digitizer TouchPad
/// in DeviceUsagePairs) so ANY non-Apple / OpenCore touchpad works automatically.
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
        // Match ALL HID devices so composite I2C/USB/PS2 touchpads whose PrimaryUsagePage is
        // GenericDesktop/Mouse or Keyboard (with Digitizer TouchPad inside DeviceUsagePairs) are found!
        IOHIDManagerSetDeviceMatching(mgr, nil)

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
        manager = nil

        // Unregister all callbacks BEFORE unscheduling/closing so IOHIDManagerClose
        // can never invoke a callback with a dangling context pointer.
        IOHIDManagerRegisterDeviceMatchingCallback(mgr, nil, nil)
        IOHIDManagerRegisterDeviceRemovalCallback(mgr, nil, nil)
        IOHIDManagerRegisterInputValueCallback(mgr, nil, nil)
        IOHIDManagerUnscheduleFromRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))

        lock.lock()
        activeDevices.removeAll()
        contactsByKey.removeAll()
        lock.unlock()
        onDeviceCountChanged(0)
    }

    private func isTouchpadHIDDevice(_ device: IOHIDDevice) -> Bool {
        // Check DeviceUsagePairs for Digitizer (0x0D) + TouchPad (0x05) / TouchScreen (0x04) / Finger (0x22) / Digitizer (0x01)
        if let pairs = IOHIDDeviceGetProperty(device, kIOHIDDeviceUsagePairsKey as CFString) as? [[String: Any]] {
            for pair in pairs {
                let page = (pair[kIOHIDDeviceUsagePageKey as String] as? Int) ?? 0
                let usage = (pair[kIOHIDDeviceUsageKey as String] as? Int) ?? 0
                if page == kHIDPage_Digitizer && (usage == kHIDUsage_Dig_TouchPad || usage == kHIDUsage_Dig_TouchScreen || usage == kHIDUsage_Dig_Finger || usage == 1) {
                    return true
                }
            }
        }

        // Also check PrimaryUsagePage directly
        let primaryPage = (IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsagePageKey as CFString) as? Int) ?? 0
        let primaryUsage = (IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsageKey as CFString) as? Int) ?? 0
        if primaryPage == kHIDPage_Digitizer && (primaryUsage == kHIDUsage_Dig_TouchPad || primaryUsage == kHIDUsage_Dig_TouchScreen) {
            return true
        }

        return false
    }

    fileprivate func handleDeviceMatched(_ device: IOHIDDevice) {
        guard isTouchpadHIDDevice(device) else { return }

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
            contactsByKey = contactsByKey.filter { $0.value.tipSwitch }
            // Wait until active contacts have real X/Y coordinates instead of emitting placeholder (0.5, 0.5)
            let incomplete = contactsByKey.values.contains { !$0.hasX || !$0.hasY }
            if incomplete {
                shouldEmitFrame = false
            } else {
                snapshot = contactsByKey.values.map { c in
                    TouchContact(
                        identifier: c.identifier + 1000,
                        state: 4, // MTTouchStateTouching = 4
                        x: c.x,
                        y: c.y,
                        size: 1.0,
                        majorAxis: 8.0
                    )
                }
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
