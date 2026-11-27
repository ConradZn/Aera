import Foundation
import AppKit
import Darwin
import IOKit
import IOKit.hidsystem

enum CursorCurveMode: String, CaseIterable {
    case windowsPrecision = "windows"
    case linear = "linear"
}

struct PointerFeelConfig: Equatable {
    var enabled: Bool
    var mode: CursorCurveMode
    var speed: Double           // 0.4 ... 2.5 (1.00 = natural comfortable desktop speed)
    var acceleration: Double    // 0.0 ... 1.0 (0.35 = gentle Windows Precision EPP curve)
    var smoothing: Double       // kept for UserDefaults compatibility (unused in pure kernel mode)
}

/// 100% Kernel-Native Trackpad Cursor Feel Engine (zero CGWarpMouseCursorPosition!).
///
/// Directly configures macOS's native IOHID trackpad service (`HIDPointerResolution` +
/// `HIDTrackpadAcceleration`) — the exact same mechanism used by LinearMouse:
/// - Zero cursor warping, zero feedback loops, zero CPU overhead, native 120Hz smoothness
/// - Affects ONLY trackpads (`HIDPointerAccelerationType == "HIDTrackpadAcceleration"`),
///   leaving external USB & Bluetooth mice 100% untouched
/// - Safely saves and restores original macOS `HIDPointerResolution` and `HIDTrackpadAcceleration`
///   whenever disabled or when SnapDrag quits.
final class PointerFeelEngine {
    private static let savedAccelKey = "SnapDrag.savedSystemTrackpadAccel"
    private static let savedResolutionKey = "SnapDrag.savedSystemTrackpadResolution"

    private typealias CreateWithTypeFn = @convention(c) (CFAllocator?, Int32, CFDictionary?) -> Unmanaged<AnyObject>?
    private typealias CopyServicesFn = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias CopyPropFn = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias SetPropFn = @convention(c) (AnyObject, CFString, AnyObject) -> Bool

    private var iokitHandle: UnsafeMutableRawPointer?
    private var fnCreateWithType: CreateWithTypeFn?
    private var fnCopyServices: CopyServicesFn?
    private var fnCopyProp: CopyPropFn?
    private var fnSetProp: SetPropFn?

    private var config: PointerFeelConfig
    private var isOverridden: Bool = false
    private var savedAccel: Double?
    private var savedResolution: Int64?
    private var wakeObserver: NSObjectProtocol?

    init(config: PointerFeelConfig) {
        self.config = config
        if let a = UserDefaults.standard.object(forKey: Self.savedAccelKey) as? Double, a > 0.001 {
            self.savedAccel = a
        }
        if let r = UserDefaults.standard.object(forKey: Self.savedResolutionKey) as? Int64, r > 1_000_000 {
            self.savedResolution = r
        }
        loadIOKitHIDClientSymbols()
    }

    deinit {
        stop()
        if let h = iokitHandle {
            dlclose(h)
        }
    }

    private func loadIOKitHIDClientSymbols() {
        guard let h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY) else { return }
        iokitHandle = h
        if let s1 = dlsym(h, "IOHIDEventSystemClientCreateWithType"),
           let s2 = dlsym(h, "IOHIDEventSystemClientCopyServices"),
           let s3 = dlsym(h, "IOHIDServiceClientCopyProperty"),
           let s4 = dlsym(h, "IOHIDServiceClientSetProperty") {
            fnCreateWithType = unsafeBitCast(s1, to: CreateWithTypeFn.self)
            fnCopyServices = unsafeBitCast(s2, to: CopyServicesFn.self)
            fnCopyProp = unsafeBitCast(s3, to: CopyPropFn.self)
            fnSetProp = unsafeBitCast(s4, to: SetPropFn.self)
        }
    }

    func start(engineEnabled: Bool) {
        if wakeObserver == nil {
            wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                guard let self = self, self.isOverridden else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    self.applyCurrentKernelSettings()
                }
            }
        }
        if engineEnabled && config.enabled {
            captureBaselinesIfNeeded()
            applyCurrentKernelSettings()
        }
    }

    func stop() {
        if let obs = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            wakeObserver = nil
        }
        restoreOriginalSettings()
    }

    func updateConfig(_ newConfig: PointerFeelConfig, engineEnabled: Bool) {
        config = newConfig
        let shouldApply = engineEnabled && newConfig.enabled
        if shouldApply {
            if !isOverridden {
                captureBaselinesIfNeeded()
            }
            applyCurrentKernelSettings()
        } else if isOverridden {
            restoreOriginalSettings()
        }
    }

    // MARK: - Kernel Trackpad Property Control

    private func trackpadHIDServices() -> [AnyObject] {
        guard let createWithType = fnCreateWithType,
              let copyServices = fnCopyServices,
              let copyProp = fnCopyProp else {
            return []
        }
        // clientType 1 = Monitor/Service access (verified writeable on macOS 13-26)
        guard let client = createWithType(kCFAllocatorDefault, 1, nil)?.takeRetainedValue(),
              let services = copyServices(client)?.takeRetainedValue() as? [AnyObject] else {
            return []
        }
        return services.filter { svc in
            let accelType = copyProp(svc, "HIDPointerAccelerationType" as CFString)?.takeRetainedValue() as? String ?? ""
            return accelType == "HIDTrackpadAcceleration"
        }
    }

    private func captureBaselinesIfNeeded() {
        if let curAccel = readSystemTrackpadAcceleration(), curAccel > 0.001 {
            savedAccel = curAccel
            UserDefaults.standard.set(curAccel, forKey: Self.savedAccelKey)
        }

        if let copyProp = fnCopyProp,
           let first = trackpadHIDServices().first,
           let resNum = copyProp(first, "HIDPointerResolution" as CFString)?.takeRetainedValue() as? NSNumber {
            let resVal = resNum.int64Value
            if resVal > 1_000_000 {
                savedResolution = resVal
                UserDefaults.standard.set(resVal, forKey: Self.savedResolutionKey)
            }
        }
    }

    private func applyCurrentKernelSettings() {
        let baseRes = Double(savedResolution ?? 26_214_400) // Default 400 DPI (400 << 16)
        let clampedSpeed = min(max(config.speed, 0.4), 2.5)

        let targetAccel: Double
        let speedCompensation: Double

        switch config.mode {
        case .linear:
            // HIDAccelIndex = 0: GainLinear = 1.0, Cubic = 0, Parabolic = 0 (100% pure linear!)
            targetAccel = 0.0
            // Compensate Apple's low 0.0 baseline via kernel HIDPointerResolution so 1.00x feels natural
            speedCompensation = 1.85

        case .windowsPrecision:
            // Gentle Windows-like progressive acceleration (0.0 .. 0.70, default 0.35 -> 0.245)
            // Avoids macOS's aggressive high-speed cubic/parabolic S-curve overshoot!
            let a = min(max(config.acceleration, 0.0), 1.0)
            targetAccel = a * 0.70
            speedCompensation = 1.85 - (a * 0.75)
        }

        // Higher HIDPointerResolution = slower, Lower HIDPointerResolution = faster (inversely proportional!)
        let effectiveScale = max(0.35, min(clampedSpeed * speedCompensation, 4.5))
        let targetRes = Int64((baseRes / effectiveScale).rounded())
        // Hard safety bounds: 80 DPI .. 1200 DPI (in 16.16 fixed point)
        let safeRes = min(max(targetRes, 5_242_880), 78_643_200)

        writeSystemTrackpadAcceleration(targetAccel)
        writeTrackpadResolution(safeRes)
        isOverridden = true
    }

    private func restoreOriginalSettings() {
        guard isOverridden else { return }
        writeSystemTrackpadAcceleration(savedAccel ?? 0.875)
        writeTrackpadResolution(savedResolution ?? 26_214_400)
        isOverridden = false
    }

    private func writeTrackpadResolution(_ resolution: Int64) {
        guard let setProp = fnSetProp else { return }
        let num = NSNumber(value: resolution)
        for svc in trackpadHIDServices() {
            _ = setProp(svc, "HIDPointerResolution" as CFString, num)
        }
    }

    @available(macOS, deprecated: 10.12)
    private func readSystemTrackpadAcceleration() -> Double? {
        let handle = NXOpenEventStatus()
        guard handle != 0 else { return nil }
        defer { NXCloseEventStatus(handle) }
        var accel: Double = 0
        let kr = IOHIDGetAccelerationWithKey(handle, kIOHIDTrackpadAccelerationType as CFString, &accel)
        return (kr == KERN_SUCCESS) ? accel : nil
    }

    @available(macOS, deprecated: 10.12)
    private func writeSystemTrackpadAcceleration(_ value: Double) {
        let handle = NXOpenEventStatus()
        guard handle != 0 else { return }
        defer { NXCloseEventStatus(handle) }
        _ = IOHIDSetAccelerationWithKey(handle, kIOHIDTrackpadAccelerationType as CFString, value)
    }
}
