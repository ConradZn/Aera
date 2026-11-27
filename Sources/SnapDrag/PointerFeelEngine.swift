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
    var smoothing: Double       // kept for UserDefaults compatibility
}

/// 100% Kernel-Native Trackpad Cursor Feel Engine (zero CGWarpMouseCursorPosition!).
///
/// Directly configures macOS's native IOHID trackpad service (`HIDPointerResolution` +
/// `HIDTrackpadAcceleration`) while keeping `IOHIDEventSystemClient` strongly retained
/// for the entire service access scope (preventing use-after-free crashes).
final class PointerFeelEngine {
    private static let savedAccelKey = "SnapDrag.savedSystemTrackpadAccel"
    private static let savedResolutionKey = "SnapDrag.savedSystemTrackpadResolution"

    private typealias CreateWithTypeFn = @convention(c) (CFAllocator?, Int32, CFDictionary?) -> UnsafeMutableRawPointer?
    private typealias CopyServicesFn = @convention(c) (UnsafeMutableRawPointer) -> Unmanaged<CFArray>?
    private typealias CopyPropFn = @convention(c) (UnsafeMutableRawPointer, CFString) -> Unmanaged<CFTypeRef>?
    private typealias SetPropFn = @convention(c) (UnsafeMutableRawPointer, CFString, CFTypeRef) -> Bool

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

    // MARK: - Scoped Safe Kernel Trackpad Access (Client stays alive for entire closure!)

    private func withTrackpadServices(_ body: (_ services: [UnsafeMutableRawPointer]) -> Void) {
        guard let createWithType = fnCreateWithType,
              let copyServices = fnCopyServices,
              let copyProp = fnCopyProp else {
            return
        }
        guard let clientRaw = createWithType(kCFAllocatorDefault, 1, nil) else {
            return
        }
        defer {
            Unmanaged<AnyObject>.fromOpaque(clientRaw).release()
        }

        guard let servicesCF = copyServices(clientRaw)?.takeRetainedValue() else {
            return
        }

        let count = CFArrayGetCount(servicesCF)
        var matched: [UnsafeMutableRawPointer] = []
        matched.reserveCapacity(count)

        for i in 0..<count {
            guard let ptr = CFArrayGetValueAtIndex(servicesCF, i) else { continue }
            let svc = UnsafeMutableRawPointer(mutating: ptr)
            if let prop = copyProp(svc, "HIDPointerAccelerationType" as CFString)?.takeRetainedValue() as? String,
               prop == "HIDTrackpadAcceleration" {
                matched.append(svc)
            }
        }

        // `clientRaw` and `servicesCF` stay alive across the entire `body(matched)` call!
        body(matched)
        _ = servicesCF
    }

    private func captureBaselinesIfNeeded() {
        if savedAccel == nil, let curAccel = readSystemTrackpadAcceleration(), curAccel > 0.001 {
            savedAccel = curAccel
            UserDefaults.standard.set(curAccel, forKey: Self.savedAccelKey)
        }

        if savedResolution == nil, let copyProp = fnCopyProp {
            withTrackpadServices { services in
                guard let first = services.first,
                      let resObj = copyProp(first, "HIDPointerResolution" as CFString)?.takeRetainedValue() as? NSNumber else {
                    return
                }
                let resVal = resObj.int64Value
                if resVal > 1_000_000 {
                    self.savedResolution = resVal
                    UserDefaults.standard.set(resVal, forKey: Self.savedResolutionKey)
                }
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
            targetAccel = 0.0
            speedCompensation = 1.85

        case .windowsPrecision:
            let a = min(max(config.acceleration, 0.0), 1.0)
            targetAccel = a * 0.70
            speedCompensation = 1.85 - (a * 0.75)
        }

        let effectiveScale = max(0.35, min(clampedSpeed * speedCompensation, 4.5))
        let targetRes = Int64((baseRes / effectiveScale).rounded())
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
        let num: CFNumber = NSNumber(value: resolution)
        withTrackpadServices { services in
            for svc in services {
                _ = setProp(svc, "HIDPointerResolution" as CFString, num)
            }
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
