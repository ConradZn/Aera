import AppKit
import SwiftUI
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore()
    private var engine: DragEngine!
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var permissionPollTimer: Timer?
    private var eventMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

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
            self?.settings.liveTouchCount = count
            self?.settings.activeTouchSource = source
        }

        engine.onEventTapStateChanged = { [weak self] active in
            self?.settings.isEventTapActive = active
        }

        engine.onDragCompleted = { [weak self] in
            self?.settings.totalDragsCount += 1
        }

        setupMenuBar()
        startEngineOrWaitForAccessibility()
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionPollTimer?.invalidate()
        engine?.stop()
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.action = #selector(togglePopover(_:))
            button.target = self
            button.toolTip = "SnapDrag — Zero-delay Double-Tap to Drag"
        }

        let contentView = PopoverView(
            settings: settings,
            onOpenAccessibilitySettings: { [weak self] in
                self?.openAccessibilitySettings()
            },
            onOpenTrackpadSettings: { [weak self] in
                self?.openTrackpadAccessibilitySettings()
            },
            onReattachDevices: { [weak self] in
                self?.engine.stop()
                _ = self?.engine.start()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )

        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: contentView)

        updateStatusIcon()
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }
        let symbolName: String
        switch settings.liveStatus {
        case .disabled:
            symbolName = "hand.tap"
        case .waitingForPermission:
            symbolName = "exclamationmark.triangle"
        case .dragging:
            symbolName = "hand.draw.fill"
        case .idle, .armed:
            symbolName = "hand.tap.fill"
        }

        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "SnapDrag")?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        button.image = image
        button.appearsDisabled = (settings.liveStatus == .disabled)
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            settings.refreshSystemTrackpadPreferences()
            settings.refreshLaunchAtLoginStatus()
            settings.isAccessibilityGranted = AXIsProcessTrusted()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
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
            // Prompt macOS Accessibility dialog on first run
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            let options = [key: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }

        settings.liveStatus = .waitingForPermission
        updateStatusIcon()

        // Poll every 1s until user enables Accessibility in System Settings, then auto-start immediately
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
