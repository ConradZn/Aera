import Foundation
import AppKit
import IOKit
import IOKit.hidsystem

enum CursorCurveMode: String, CaseIterable {
    case windowsPrecision = "windows"
    case linear = "linear"
}

struct PointerFeelConfig: Equatable {
    var enabled: Bool
    var mode: CursorCurveMode
    var speed: Double           // 0.0 ... 3.0 -> maps directly to kernel HIDTrackpadAcceleration
    var acceleration: Double    // kept for UserDefaults compatibility
    var smoothing: Double       // kept for UserDefaults compatibility
}

/// 100% Kernel-Native Trackpad Tracking & Curve Controller (zero warping, 0% CPU).
///
/// Uses macOS's verified live `IOHIDSetAccelerationWithKey(kIOHIDTrackpadAccelerationType)`
/// API which directly controls the trackpad's native `HIDAccelCurves` index in real time
/// (0.0 = pure linear zero-acceleration curve; 0.1–3.0 = smooth progressive tracking speed)
/// while leaving external USB & Bluetooth mice (`kIOHIDMouseAccelerationType`) 100% untouched.
final class PointerFeelEngine {
    private static let savedAccelKey = "SnapDrag.savedSystemTrackpadAccel"

    private var config: PointerFeelConfig
    private var isOverridden: Bool = false
    private var savedAccel: Double?
    private var wakeObserver: NSObjectProtocol?

    init(config: PointerFeelConfig) {
        self.config = config
        if let a = UserDefaults.standard.object(forKey: Self.savedAccelKey) as? Double, a > 0.001 {
            self.savedAccel = a
        }
    }

    deinit {
        stop()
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
            captureBaselineIfNeeded()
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
                captureBaselineIfNeeded()
            }
            applyCurrentKernelSettings()
        } else if isOverridden {
            restoreOriginalSettings()
        }
    }

    private func captureBaselineIfNeeded() {
        if savedAccel == nil, let cur = readSystemTrackpadAcceleration(), cur > 0.001 {
            savedAccel = cur
            UserDefaults.standard.set(cur, forKey: Self.savedAccelKey)
        }
    }

    private func applyCurrentKernelSettings() {
        let target: Double
        switch config.mode {
        case .linear:
            // HIDAccelIndex = 0: GainLinear = 1.0, Cubic = 0, Parabolic = 0 (pure linear, zero accel)
            target = 0.0
        case .windowsPrecision:
            target = min(max(config.speed, 0.0), 3.0)
        }
        writeSystemTrackpadAcceleration(target)
        isOverridden = true
    }

    private func restoreOriginalSettings() {
        guard isOverridden else { return }
        writeSystemTrackpadAcceleration(savedAccel ?? 0.875)
        isOverridden = false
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
