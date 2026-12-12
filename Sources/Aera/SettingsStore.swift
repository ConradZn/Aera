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
    var pointerFeel: PointerFeelConfig
}

final class SettingsStore: ObservableObject {
    private enum Keys {
        static let language = "Aera.language"
        static let isEnabled = "Aera.isEnabled"
        static let preventAccidentalClick = "Aera.preventAccidentalClick"
        static let doubleTapWindowMs = "Aera.doubleTapWindowMs"
        static let dragStartDistancePt = "Aera.dragStartDistancePt"
        static let holdToDragMs = "Aera.holdToDragMs"
        static let pointerFeelEnabled = "Aera.pointerFeelEnabled"
        static let pointerCurveMode = "Aera.pointerCurveMode"
        static let pointerSpeed = "Aera.pointerSpeed"
        static let pointerAccel = "Aera.pointerAccel"
        static let pointerSmoothing = "Aera.pointerSmoothing"
    }

    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Keys.language)
        }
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

    // MARK: - Bonus: Windows Precision Cursor Feel (OpenCore / Trackpad)

    @Published var pointerFeelEnabled: Bool {
        didSet {
            UserDefaults.standard.set(pointerFeelEnabled, forKey: Keys.pointerFeelEnabled)
            onConfigChanged?(currentConfig)
        }
    }

    @Published var pointerCurveMode: CursorCurveMode {
        didSet {
            UserDefaults.standard.set(pointerCurveMode.rawValue, forKey: Keys.pointerCurveMode)
            onConfigChanged?(currentConfig)
        }
    }

    @Published var pointerSpeed: Double {
        didSet {
            UserDefaults.standard.set(pointerSpeed, forKey: Keys.pointerSpeed)
            onConfigChanged?(currentConfig)
        }
    }

    @Published var pointerAccel: Double {
        didSet {
            UserDefaults.standard.set(pointerAccel, forKey: Keys.pointerAccel)
            onConfigChanged?(currentConfig)
        }
    }

    @Published var pointerSmoothing: Double {
        didSet {
            UserDefaults.standard.set(pointerSmoothing, forKey: Keys.pointerSmoothing)
            onConfigChanged?(currentConfig)
        }
    }

    @Published var launchAtLogin: Bool = false

    /// System diagnostics refreshed live and when opening the popover.
    @Published var isAccessibilityGranted: Bool = false
    @Published var isMacOSBuiltInDraggingEnabled: Bool = false
    @Published var isMacOSTapToClickEnabled: Bool = true
    @Published var updateState: AeraUpdateState = .idle

    var currentAppVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.6.1"
    }
    @Published var connectedTrackpadCount: Int = 0
    @Published var liveStatus: DragEngineStatus = .idle
    @Published var liveTouchCount: Int = 0
    @Published var activeTouchSource: String = ""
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
            tapMaxDurationSeconds: 0.28,
            pointerFeel: PointerFeelConfig(
                enabled: pointerFeelEnabled,
                mode: pointerCurveMode,
                speed: pointerSpeed,
                acceleration: pointerAccel,
                smoothing: pointerSmoothing
            )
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
        if ud.object(forKey: Keys.pointerFeelEnabled) == nil {
            ud.set(false, forKey: Keys.pointerFeelEnabled)
        }
        if ud.object(forKey: Keys.pointerCurveMode) == nil {
            ud.set(CursorCurveMode.windowsPrecision.rawValue, forKey: Keys.pointerCurveMode)
        }
        if ud.object(forKey: Keys.pointerSpeed) == nil {
            ud.set(1.25, forKey: Keys.pointerSpeed)
        }
        if ud.object(forKey: Keys.pointerAccel) == nil {
            ud.set(0.40, forKey: Keys.pointerAccel)
        }
        if ud.object(forKey: Keys.pointerSmoothing) == nil {
            ud.set(0.0, forKey: Keys.pointerSmoothing)
        }

        self.language = AppLanguage(rawValue: ud.string(forKey: Keys.language) ?? "") ?? AppLanguage.defaultForSystem
        self.isEnabled = ud.bool(forKey: Keys.isEnabled)
        self.preventAccidentalClick = ud.bool(forKey: Keys.preventAccidentalClick)
        self.doubleTapWindowMs = ud.double(forKey: Keys.doubleTapWindowMs)
        self.dragStartDistancePt = ud.double(forKey: Keys.dragStartDistancePt)
        self.holdToDragMs = ud.double(forKey: Keys.holdToDragMs)
        self.pointerFeelEnabled = ud.bool(forKey: Keys.pointerFeelEnabled)
        self.pointerCurveMode = CursorCurveMode(rawValue: ud.string(forKey: Keys.pointerCurveMode) ?? "") ?? .windowsPrecision
        self.pointerSpeed = ud.double(forKey: Keys.pointerSpeed)
        self.pointerAccel = ud.double(forKey: Keys.pointerAccel)
        self.pointerSmoothing = ud.double(forKey: Keys.pointerSmoothing)

        refreshLaunchAtLoginStatus()
        refreshSystemTrackpadPreferences()
    }

    func resetDefaults() {
        preventAccidentalClick = true
        doubleTapWindowMs = 220.0
        dragStartDistancePt = 2.5
        holdToDragMs = 160.0
    }

    func resetPointerFeelDefaults() {
        pointerCurveMode = .windowsPrecision
        pointerSpeed = 1.25
        pointerAccel = 0.40
        pointerSmoothing = 0.0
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

    func checkForUpdates() {
        guard case .checking = updateState else {
            updateState = .checking
            guard let url = URL(string: "https://api.github.com/repos/ConradZn/Aera/releases/latest") else {
                updateState = .failed
                return
            }
            var req = URLRequest(url: url)
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.setValue("Aera/\(currentAppVersion)", forHTTPHeaderField: "User-Agent")
            req.timeoutInterval = 12

            URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
                guard let self = self else { return }
                let httpOK = (resp as? HTTPURLResponse).map { (200...299).contains($0.statusCode) } ?? false
                guard err == nil, httpOK, let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rawTag = json["tag_name"] as? String else {
                    DispatchQueue.main.async { self.updateState = .failed }
                    return
                }
                let latest = rawTag.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
                let htmlURLStr = (json["html_url"] as? String) ?? "https://github.com/ConradZn/Aera/releases/latest"
                let releaseURL = URL(string: htmlURLStr) ?? URL(string: "https://github.com/ConradZn/Aera/releases/latest")!
                let newer = Self.isVersion(latest, newerThan: self.currentAppVersion)
                DispatchQueue.main.async {
                    if newer {
                        self.updateState = .available(version: latest, url: releaseURL)
                    } else {
                        self.updateState = .upToDate(version: latest)
                    }
                }
            }.resume()
            return
        }
    }

    private static func isVersion(_ a: String, newerThan b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0.filter(\.isNumber)) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0.filter(\.isNumber)) ?? 0 }
        let n = max(pa.count, pb.count)
        for i in 0..<n {
            let va = i < pa.count ? pa[i] : 0
            let vb = i < pb.count ? pb[i] : 0
            if va != vb { return va > vb }
        }
        return false
    }
}

enum AeraUpdateState: Equatable {
    case idle
    case checking
    case upToDate(version: String)
    case available(version: String, url: URL)
    case failed
}
