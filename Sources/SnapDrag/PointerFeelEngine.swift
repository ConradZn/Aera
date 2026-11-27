import Foundation
import CoreGraphics
import IOKit
import IOKit.hidsystem

enum CursorCurveMode: String, CaseIterable {
    case windowsPrecision = "windows"
    case linear = "linear"
}

struct PointerFeelConfig: Equatable {
    var enabled: Bool
    var mode: CursorCurveMode
    var speed: Double           // 0.5 ... 3.0 (default 1.35)
    var acceleration: Double    // 0.0 ... 1.0 (default 0.45 in Windows mode)
    var smoothing: Double       // 0.0 ... 0.5 (default 0.0, optional I2C jitter filter)
}

/// Native Windows Precision Touchpad cursor ballistics engine for macOS & OpenCore.
///
/// 1. Disables macOS's non-linear trackpad S-curve via IOKit (`HIDTrackpadAcceleration = -1.0`)
///    while keeping external USB/Bluetooth mice (`HIDMouseAcceleration`) 100% untouched, and
///    safely restores the user's original trackpad acceleration on disable / quit.
/// 2. Applies a sub-pixel Windows Precision EPP (or pure 1:1 linear) ballistic curve ONLY
///    when a trackpad finger is touching (`activeContactCount >= 1`).
final class PointerFeelEngine {
    private static let savedAccelDefaultsKey = "SnapDrag.savedSystemTrackpadAccel"

    private var config: PointerFeelConfig
    private var isHardwareCurveOverridden: Bool = false
    private var savedSystemTrackpadAccel: Double?

    // Sub-pixel fractional accumulators & optional EMA smoothing
    private var remX: Double = 0
    private var remY: Double = 0
    private var smoothDx: Double = 0
    private var smoothDy: Double = 0

    // Cached online display bounds (CG global top-left coordinates)
    private var displayRects: [CGRect] = []
    private var lastDisplayRefresh: Double = 0

    /// Calibration factor that brings Apple's pure-linear HIDAccelIndex=0 curve (0.0)
    /// from Apple's leftmost "slow" notch up to natural 1.0x Windows Precision speed.
    private let linearBaseCalibration: Double = 2.8

    init(config: PointerFeelConfig) {
        self.config = config
        if let stored = UserDefaults.standard.object(forKey: Self.savedAccelDefaultsKey) as? Double,
           stored > 0.001 {
            self.savedSystemTrackpadAccel = stored
        }
        // Prevent legacy 250ms post-warp event suppression
        CGEventSource(stateID: .combinedSessionState)?.localEventsSuppressionInterval = 0.0
        refreshDisplayBounds()
    }

    deinit {
        restoreSystemTrackpadAcceleration()
    }

    func updateConfig(_ newConfig: PointerFeelConfig, engineEnabled: Bool) {
        config = newConfig
        let shouldOverride = engineEnabled && newConfig.enabled
        if shouldOverride && !isHardwareCurveOverridden {
            applyLinearHardwareTrackpadBase()
        } else if !shouldOverride && isHardwareCurveOverridden {
            restoreSystemTrackpadAcceleration()
        }
        resetAccumulators()
    }

    func start(engineEnabled: Bool) {
        refreshDisplayBounds()
        if engineEnabled && config.enabled {
            applyLinearHardwareTrackpadBase()
        }
    }

    func stop() {
        restoreSystemTrackpadAcceleration()
        resetAccumulators()
    }

    func resetAccumulators() {
        remX = 0
        remY = 0
        smoothDx = 0
        smoothDy = 0
    }

    /// Processes a trackpad pointer event in-place (called ONLY while a finger is touching the trackpad).
    /// Returns the new cursor position if warped, or nil if left unmodified.
    @discardableResult
    func processTrackpadMove(event: CGEvent, now: Double) -> CGPoint? {
        guard config.enabled else { return nil }

        let rawDx = event.getDoubleValueField(.mouseEventDeltaX)
        let rawDy = event.getDoubleValueField(.mouseEventDeltaY)
        if rawDx == 0 && rawDy == 0 {
            return nil
        }

        // Optional light EMA smoothing for noisy OpenCore I2C/PS2 sensors
        let dx: Double
        let dy: Double
        if config.smoothing > 0.01 {
            let alpha = 1.0 - min(config.smoothing, 0.55)
            smoothDx = alpha * rawDx + (1.0 - alpha) * smoothDx
            smoothDy = alpha * rawDy + (1.0 - alpha) * smoothDy
            dx = smoothDx
            dy = smoothDy
        } else {
            dx = rawDx
            dy = rawDy
        }

        let speedMag = hypot(dx, dy)
        let calibratedBase = config.speed * linearBaseCalibration
        let gain: Double

        switch config.mode {
        case .linear:
            gain = calibratedBase

        case .windowsPrecision:
            // Windows Precision Touchpad curve on top of Apple's pure-linear 0.0 baseline:
            // - Low speed (<= 1.2 pt/frame): crisp 1:1 linear micro-aiming
            // - Medium speed (1.2 .. 12.0 pt/frame): smooth progressive Windows EPP ramp
            // - High speed (>= 12.0 pt/frame): clean upper cap (no sudden macOS overshoot)
            let accel = config.acceleration
            if speedMag <= 1.2 || accel <= 0.001 {
                gain = calibratedBase
            } else {
                let t = min(max((speedMag - 1.2) / 10.8, 0.0), 1.0)
                let smooth = t * t * (3.0 - 2.0 * t)
                gain = calibratedBase * (1.0 + accel * 1.35 * smooth)
            }
        }

        // Fast path: if gain is ~1.0 and no smoothing, raw linear hardware movement already matches!
        if abs(gain - 1.0) < 0.005 && config.smoothing <= 0.01 {
            return nil
        }

        // WindowServer already moved the cursor by (rawDx, rawDy) using Apple's pure linear
        // HIDAccelIndex=0 curve (proper 400 DPI scaling, zero parabolic/cubic curve!).
        // Compute additional delta needed beyond raw movement, preserving sub-pixel precision.
        let desiredDx = dx * gain
        let desiredDy = dy * gain
        // Hard safety clamp on per-frame delta so cursor can NEVER fly uncontrollably on any sensor
        let clampedExtraX = min(max(desiredDx - rawDx, -55.0), 55.0)
        let clampedExtraY = min(max(desiredDy - rawDy, -55.0), 55.0)
        let extraDx = clampedExtraX + remX
        let extraDy = clampedExtraY + remY

        let stepX = extraDx.rounded(.towardZero)
        let stepY = extraDy.rounded(.towardZero)
        remX = extraDx - stepX
        remY = extraDy - stepY

        if stepX == 0 && stepY == 0 {
            return nil
        }

        if now - lastDisplayRefresh > 3.0 {
            refreshDisplayBounds()
            lastDisplayRefresh = now
        }

        let cur = event.location
        let target = clampToDisplays(CGPoint(x: cur.x + stepX, y: cur.y + stepY), fallbackFrom: cur)

        // Move hardware cursor cleanly without triggering 250ms post-warp suppression
        CGAssociateMouseAndMouseCursorPosition(boolean_t(1))
        CGWarpMouseCursorPosition(target)
        event.location = target
        event.setDoubleValueField(.mouseEventDeltaX, value: desiredDx)
        event.setDoubleValueField(.mouseEventDeltaY, value: desiredDy)
        return target
    }

    // MARK: - IOKit Trackpad Curve Override (Trackpad ONLY — External Mouse Untouched!)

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

    private func applyLinearHardwareTrackpadBase() {
        if let current = readSystemTrackpadAcceleration(), current > 0.001 {
            savedSystemTrackpadAccel = current
            UserDefaults.standard.set(current, forKey: Self.savedAccelDefaultsKey)
        }
        // CRITICAL: Use 0.0 (HIDAccelIndex = 0: GainLinear = 1.0, Cubic = 0, Parabolic = 0),
        // NEVER -1.0! On high-DPI Apple/VoodooInput trackpads (400 DPI), -1.0 bypasses the
        // HIDPointerResolution divider and makes raw counts ~8x too fast!
        writeSystemTrackpadAcceleration(0.0)
        isHardwareCurveOverridden = true
    }

    private func restoreSystemTrackpadAcceleration() {
        guard isHardwareCurveOverridden else { return }
        let restoreValue = savedSystemTrackpadAccel ?? 0.875
        writeSystemTrackpadAcceleration(restoreValue)
        isHardwareCurveOverridden = false
    }

    // MARK: - Multi-Monitor Safe Clamping

    private func refreshDisplayBounds() {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { return }
        displayRects = ids.prefix(Int(count)).map { CGDisplayBounds($0) }
    }

    private func clampToDisplays(_ pt: CGPoint, fallbackFrom current: CGPoint) -> CGPoint {
        guard !displayRects.isEmpty else { return pt }

        // If target lies inside ANY online display, allow seamless multi-monitor crossing!
        for r in displayRects {
            if pt.x >= r.minX && pt.x < r.maxX && pt.y >= r.minY && pt.y < r.maxY {
                return pt
            }
        }

        // Otherwise clamp cleanly inside the display containing the current cursor
        let activeRect = displayRects.first(where: { $0.contains(current) }) ?? displayRects[0]
        return CGPoint(
            x: min(max(pt.x, activeRect.minX), activeRect.maxX - 1.0),
            y: min(max(pt.y, activeRect.minY), activeRect.maxY - 1.0)
        )
    }
}
