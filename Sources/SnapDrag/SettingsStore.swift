import Foundation
import ServiceManagement
import Combine

/// Thread-safe snapshot of engine tuning settings passed into the real-time DragEngine.
struct DragConfig: Equatable {
    var isEnabled: Bool
    var preventAccidentalClick: Bool
    var doubleTapWindowSeconds: Double
    var dragStartDistancePt: Double
    var holdToDragSeconds: Double
    var tapMaxDurationSeconds: Double
}

final class SettingsStore: ObservableObject {
    private enum Keys {
        static let isEnabled = "SnapDrag.isEnabled"
        static let preventAccidentalClick = "SnapDrag.preventAccidentalClick"
        static let doubleTapWindowMs = "SnapDrag.doubleTapWindowMs"
        static let dragStartDistancePt = "SnapDrag.dragStartDistancePt"
        static let holdToDragMs = "SnapDrag.holdToDragMs"
    }

    @Published var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Keys.isEnabled)
            onConfigChanged?(currentConfig)
        }
    }

    /// Windows Precision Touchpad mode: defers Tap 1 click during double-tap window so
    /// double-tap-dragging on links, buttons, or checkboxes never accidentally clicks them first.
    @Published var preventAccidentalClick: Bool {
        didSet {
            UserDefaults.standard.set(preventAccidentalClick, forKey: Keys.preventAccidentalClick)
            onConfigChanged?(currentConfig)
        }
    }

    /// Maximum gap (ms) between Tap 1 lift and Touch 2 down to trigger double-tap-drag.
    @Published var doubleTapWindowMs: Double {
        didSet {
            UserDefaults.standard.set(doubleTapWindowMs, forKey: Keys.doubleTapWindowMs)
            onConfigChanged?(currentConfig)
        }
    }

    /// Minimum cursor movement (points) on Touch 2 before engaging drag.
    @Published var dragStartDistancePt: Double {
        didSet {
            UserDefaults.standard.set(dragStartDistancePt, forKey: Keys.dragStartDistancePt)
            onConfigChanged?(currentConfig)
        }
    }

    /// Hold duration (ms) on Touch 2 to engage drag even before moving (for press-and-hold/sliders).
    @Published var holdToDragMs: Double {
        didSet {
            UserDefaults.standard.set(holdToDragMs, forKey: Keys.holdToDragMs)
            onConfigChanged?(currentConfig)
        }
    }

    @Published var launchAtLogin: Bool = false

    /// System diagnostics refreshed live and when opening the popover.
    @Published var isAccessibilityGranted: Bool = false
    @Published var isMacOSBuiltInDraggingEnabled: Bool = false
    @Published var isMacOSTapToClickEnabled: Bool = true
    @Published var connectedTrackpadCount: Int = 0
    @Published var liveStatus: DragEngineStatus = .idle
    @Published var liveTouchCount: Int = 0
    @Published var activeTouchSource: String = "Čeká na dotyk…"
    @Published var isEventTapActive: Bool = false
    @Published var totalDragsCount: Int = 0

    var onConfigChanged: ((DragConfig) -> Void)?

    var currentConfig: DragConfig {
        DragConfig(
            isEnabled: isEnabled,
            preventAccidentalClick: preventAccidentalClick,
            doubleTapWindowSeconds: doubleTapWindowMs / 1000.0,
            dragStartDistancePt: dragStartDistancePt,
            holdToDragSeconds: holdToDragMs / 1000.0,
            tapMaxDurationSeconds: 0.28
        )
    }

    init() {
        let ud = UserDefaults.standard
        if ud.object(forKey: Keys.isEnabled) == nil {
            ud.set(true, forKey: Keys.isEnabled)
        }
        if ud.object(forKey: Keys.preventAccidentalClick) == nil {
            ud.set(true, forKey: Keys.preventAccidentalClick)
        }
        if ud.object(forKey: Keys.doubleTapWindowMs) == nil {
            ud.set(220.0, forKey: Keys.doubleTapWindowMs)
        }
        if ud.object(forKey: Keys.dragStartDistancePt) == nil {
            ud.set(2.5, forKey: Keys.dragStartDistancePt)
        }
        if ud.object(forKey: Keys.holdToDragMs) == nil {
            ud.set(160.0, forKey: Keys.holdToDragMs)
        }

        self.isEnabled = ud.bool(forKey: Keys.isEnabled)
        self.preventAccidentalClick = ud.bool(forKey: Keys.preventAccidentalClick)
        self.doubleTapWindowMs = ud.double(forKey: Keys.doubleTapWindowMs)
        self.dragStartDistancePt = ud.double(forKey: Keys.dragStartDistancePt)
        self.holdToDragMs = ud.double(forKey: Keys.holdToDragMs)

        refreshLaunchAtLoginStatus()
        refreshSystemTrackpadPreferences()
    }

    func resetDefaults() {
        preventAccidentalClick = true
        doubleTapWindowMs = 220.0
        dragStartDistancePt = 2.5
        holdToDragMs = 160.0
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                // Can fail when running unsigned outside an app bundle; sync actual state.
            }
            refreshLaunchAtLoginStatus()
        }
    }

    func refreshLaunchAtLoginStatus() {
        if #available(macOS 13.0, *) {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        }
    }

    func refreshSystemTrackpadPreferences() {
        let builtIn = UserDefaults(suiteName: "com.apple.AppleMultitouchTrackpad")
        let bt = UserDefaults(suiteName: "com.apple.driver.AppleBluetoothMultitouch.trackpad")

        let builtInDragging = (builtIn?.integer(forKey: "Dragging") ?? 0) != 0
        let btDragging = (bt?.integer(forKey: "Dragging") ?? 0) != 0
        isMacOSBuiltInDraggingEnabled = builtInDragging || btDragging

        let builtInClicking = (builtIn?.object(forKey: "Clicking") as? Int) ?? 1
        let btClicking = (bt?.object(forKey: "Clicking") as? Int) ?? 1
        isMacOSTapToClickEnabled = (builtInClicking != 0) || (btClicking != 0)
    }
}
