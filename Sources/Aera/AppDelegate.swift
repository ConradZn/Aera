import AppKit
import SwiftUI
import ApplicationServices

/// Borderless floating Liquid Glass panel anchored strictly BELOW the menu bar icon.
/// Unlike NSPopover, expanding dynamic content (e.g. Advanced Settings) keeps the top edge
/// locked right under the menu bar and always grows DOWNWARD — never escaping off-screen!
final class LiquidGlassMenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore()
    private var engine: DragEngine!
    private var statusItem: NSStatusItem!
    private var panel: LiquidGlassMenuPanel!
    private var hostingView: NSHostingView<PopoverView>!
    private var permissionPollTimer: Timer?
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var lastIconState: (touching: Bool, dragging: Bool, warning: Bool, disabled: Bool)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSApp.applicationIconImage = AeraIcon.fullColorNSImage(size: 256)

        engine = DragEngine(config: settings.currentConfig)
        settings.onConfigChanged = { [weak self] cfg in
            self?.engine.updateConfig(cfg)
            self?.updateStatusIcon()
        }

        engine.onStatusChanged = { [weak self] status in
            self?.settings.liveStatus = status
            self?.updateStatusIcon()
        }

        engine.onDeviceCountChanged = { [weak self] count in
            self?.settings.connectedTrackpadCount = count
        }

        engine.onTouchTelemetry = { [weak self] count, source in
            guard let self = self else { return }
            self.settings.liveTouchCount = count
            self.settings.activeTouchSource = source
            self.updateStatusIcon()
        }

        engine.onEventTapStateChanged = { [weak self] active in
            self?.settings.isEventTapActive = active
        }

        engine.onDragCompleted = { [weak self] in
            self?.settings.totalDragsCount += 1
        }

        setupMenuBarAndGlassPanel()
        startEngineOrWaitForAccessibility()
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionPollTimer?.invalidate()
        removeDismissMonitors()
        engine?.stop()
    }

    private func setupMenuBarAndGlassPanel() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.action = #selector(togglePanel(_:))
            button.target = self
            button.toolTip = "Aera — Zero-delay Double-Tap to Drag"
        }

        let contentView = PopoverView(
            settings: settings,
            onOpenAccessibilitySettings: { [weak self] in
                self?.closePanel()
                self?.openAccessibilitySettings()
            },
            onOpenTrackpadSettings: { [weak self] in
                self?.closePanel()
                self?.openTrackpadAccessibilitySettings()
            },
            onReattachDevices: { [weak self] in
                guard let self = self else { return }
                self.settings.refreshSystemTrackpadPreferences()
                self.settings.isAccessibilityGranted = AXIsProcessTrusted()
                _ = self.engine.reloadTrackpads()
            },
            onHeightChanged: { [weak self] in
                DispatchQueue.main.async {
                    self?.resizeAndAnchorPanel(animated: true)
                }
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )

        hostingView = NSHostingView(rootView: contentView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false

        // Wrap SwiftUI content in native macOS 26 Liquid Glass (NSGlassEffectView) with
        // graceful ultra-thin visual effect fallback on macOS 13–15.
        let containerView: NSView
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = 20
            glass.contentView = hostingView
            containerView = glass
        } else {
            let vfx = NSVisualEffectView()
            vfx.material = .hudWindow
            vfx.blendingMode = .behindWindow
            vfx.state = .active
            vfx.wantsLayer = true
            vfx.layer?.cornerRadius = 18
            vfx.layer?.masksToBounds = true
            vfx.layer?.borderWidth = 0.75
            vfx.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
            vfx.addSubview(hostingView)
            NSLayoutConstraint.activate([
                hostingView.leadingAnchor.constraint(equalTo: vfx.leadingAnchor),
                hostingView.trailingAnchor.constraint(equalTo: vfx.trailingAnchor),
                hostingView.topAnchor.constraint(equalTo: vfx.topAnchor),
                hostingView.bottomAnchor.constraint(equalTo: vfx.bottomAnchor)
            ])
            containerView = vfx
        }

        panel = LiquidGlassMenuPanel(
            contentRect: NSRect(x: 0, y: 0, width: 326, height: 280),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isMovable = false
        panel.contentView = containerView

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppResignActive),
            name: NSApplication.didResignActiveNotification,
            object: nil
        )

        updateStatusIcon()
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }
        let isTouching = settings.liveTouchCount > 0 && settings.liveStatus != .disabled
        let isDragging = (settings.liveStatus == .dragging)
        let isWarning = (settings.liveStatus == .waitingForPermission)
        let isDisabled = (settings.liveStatus == .disabled)
        let nextState = (isTouching, isDragging, isWarning, isDisabled)

        if let prev = lastIconState, prev == nextState {
            return
        }
        lastIconState = nextState

        button.image = AeraIcon.menuBarImage(
            isTouching: isTouching,
            isDragging: isDragging,
            isWarning: isWarning
        )
        button.appearsDisabled = isDisabled
    }

    @objc private func togglePanel(_ sender: AnyObject?) {
        if panel.isVisible {
            closePanel()
        } else {
            openPanel()
        }
    }

    private func openPanel() {
        settings.refreshSystemTrackpadPreferences()
        settings.refreshLaunchAtLoginStatus()
        settings.isAccessibilityGranted = AXIsProcessTrusted()

        resizeAndAnchorPanel(animated: false)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()
        NSApp.activate(ignoringOtherApps: true)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        installDismissMonitors()
    }

    private func closePanel() {
        removeDismissMonitors()
        guard panel.isVisible else { return }
        panel.orderOut(nil)
    }

    @objc private func handleAppResignActive() {
        closePanel()
    }

    /// Computes exact top-anchored frame strictly BELOW the status bar button so opening
    /// Advanced Settings ALWAYS expands downward and NEVER clips under the top of the screen!
    private func resizeAndAnchorPanel(animated: Bool) {
        hostingView.layoutSubtreeIfNeeded()
        let fitting = hostingView.fittingSize
        let width: CGFloat = max(326, fitting.width)

        guard let button = statusItem.button,
              let buttonWindow = button.window else {
            return
        }

        let buttonRectInWindow = button.convert(button.bounds, to: nil)
        let buttonScreenRect = buttonWindow.convertToScreen(buttonRectInWindow)
        let screen = buttonWindow.screen ?? NSScreen.main ?? NSScreen.screens.first!
        let visible = screen.visibleFrame

        // Pin TOP edge strictly below menu bar button
        let maxHeight = max(200, (buttonScreenRect.minY - 12) - visible.minY)
        let height = min(fitting.height, maxHeight)

        // Center horizontally under status item, clamped cleanly inside screen bounds
        var x = buttonScreenRect.midX - width * 0.5
        x = min(max(x, visible.minX + 10), visible.maxX - width - 10)

        // Top-anchored Y: origin.y grows strictly downward!
        let topY = min(buttonScreenRect.minY - 6, visible.maxY - 6)
        let y = topY - height

        let targetFrame = NSRect(x: round(x), y: round(y), width: round(width), height: round(height))
        if animated && panel.isVisible {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(targetFrame, display: true)
            }
        } else {
            panel.setFrame(targetFrame, display: true)
        }
    }

    private func installDismissMonitors() {
        removeDismissMonitors()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.closePanel()
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.closePanel()
                return nil
            }
            return event
        }
    }

    private func removeDismissMonitors() {
        if let m = globalClickMonitor {
            NSEvent.removeMonitor(m)
            globalClickMonitor = nil
        }
        if let m = localKeyMonitor {
            NSEvent.removeMonitor(m)
            localKeyMonitor = nil
        }
    }

    private func startEngineOrWaitForAccessibility() {
        let trusted = AXIsProcessTrusted()
        settings.isAccessibilityGranted = trusted

        if trusted {
            if engine.start() {
                permissionPollTimer?.invalidate()
                permissionPollTimer = nil
                return
            }
        } else {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            let options = [key: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }

        settings.liveStatus = .waitingForPermission
        updateStatusIcon()

        permissionPollTimer?.invalidate()
        permissionPollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            let nowTrusted = AXIsProcessTrusted()
            self.settings.isAccessibilityGranted = nowTrusted
            if nowTrusted {
                if self.engine.start() {
                    timer.invalidate()
                    self.permissionPollTimer = nil
                }
            }
        }
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func openTrackpadAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
