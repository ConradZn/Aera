import SwiftUI

private enum AeraPrism {
    static let obsidian = Color(nsColor: .windowBackgroundColor)
    static let surface = Color(nsColor: .controlBackgroundColor).opacity(0.62)
    static let surface2 = Color(nsColor: .quaternaryLabelColor).opacity(0.32)
    static let border = Color(nsColor: .separatorColor).opacity(0.55)
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    static let silver = Color.accentColor
    static let chrome = Color.accentColor
    static let emerald = Color(nsColor: .systemGreen)
    static let amber = Color(nsColor: .systemOrange)
    static let rose = Color(nsColor: .systemRed)
}

private struct AeraVisualEffectFallback: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .popover
        v.blendingMode = .behindWindow
        v.state = .active
        v.wantsLayer = true
        v.layer?.cornerRadius = 20
        v.layer?.masksToBounds = true
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private struct AeraPopoverGlassModifier: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content
                .background(AeraVisualEffectFallback())
                .clipShape(shape)
                .overlay(shape.strokeBorder(Color(nsColor: .separatorColor).opacity(0.45), lineWidth: 0.75))
        }
    }
}

private struct AeraPillToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle("", isOn: $isOn)
            .toggleStyle(.switch)
            .controlSize(.small)
            .labelsHidden()
    }
}

struct PopoverView: View {
    @ObservedObject var settings: SettingsStore
    let onOpenAccessibilitySettings: () -> Void
    let onOpenTrackpadSettings: () -> Void
    let onReattachDevices: () -> Void
    let onHeightChanged: () -> Void
    let onQuit: () -> Void

    @State private var showPointerFeel: Bool = false
    @State private var showAdvanced: Bool = false

    private var t: L10n { L10n(lang: settings.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
                // Header: Native App Icon + Aera + Live Status + Master Switch
                HStack(spacing: 10) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 38, height: 38)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text("Aera")
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundColor(AeraPrism.textPrimary)

                            Text("v\(settings.currentAppVersion)")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(AeraPrism.textSecondary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Color.white.opacity(0.08), in: Capsule())
                        }

                        HStack(spacing: 5) {
                            Circle()
                                .fill(statusColor)
                                .frame(width: 6.5, height: 6.5)
                                .shadow(color: statusColor.opacity(0.75), radius: 3)
                            Text(statusLabel)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(AeraPrism.textSecondary)
                        }
                    }

                    Spacer(minLength: 4)

                    AeraPillToggle(isOn: $settings.isEnabled)
                }

                // Accessibility permission banner
                if !settings.isAccessibilityGranted {
                    bentoCard(tint: AeraPrism.amber) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "lock.shield.fill")
                                    .foregroundColor(AeraPrism.amber)
                                    .font(.system(size: 12.5))
                                Text(t.accessibilityBanner)
                                    .font(.system(size: 11))
                                    .foregroundColor(AeraPrism.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Button(action: onOpenAccessibilitySettings) {
                                Label(t.openAccessibilityBtn, systemImage: "arrow.up.right.square")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Built-in macOS Dragging conflict warning
                if settings.isMacOSBuiltInDraggingEnabled {
                    bentoCard(tint: AeraPrism.amber) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(AeraPrism.amber)
                                    .font(.system(size: 12.5))
                                Text(t.builtInDragWarning)
                                    .font(.system(size: 11))
                                    .foregroundColor(AeraPrism.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Button(action: onOpenTrackpadSettings) {
                                Text(t.openTrackpadOptionsBtn)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(AeraPrism.textPrimary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(AeraPrism.surface2, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(AeraPrism.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Live touch sensor telemetry pill
                bentoCard(tint: settings.liveTouchCount > 0 ? AeraPrism.silver : nil) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(settings.liveTouchCount > 0 ? Color.accentColor : AeraPrism.textSecondary.opacity(0.4))
                            .frame(width: 7, height: 7)
                        Text(t.touchCountLabel(settings.liveTouchCount))
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(AeraPrism.textPrimary)
                        Spacer()
                        Text(settings.activeTouchSource.isEmpty ? t.waitingForTouch : settings.activeTouchSource)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(AeraPrism.textSecondary)
                    }
                }

                // Windows Precision Mode card
                bentoCard(tint: nil) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.windowsModeTitle)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(AeraPrism.textPrimary)
                            Text(t.windowsModeSub)
                                .font(.system(size: 10.5))
                                .foregroundColor(AeraPrism.textSecondary)
                        }
                        Spacer(minLength: 6)
                        AeraPillToggle(isOn: $settings.preventAccidentalClick)
                    }
                }

                // Windows Precision Cursor (Experimental · OpenCore only)
                bentoCard(tint: settings.pointerFeelEnabled ? AeraPrism.silver : nil) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 8) {
                            Button {
                                showPointerFeel.toggle()
                                onHeightChanged()
                            } label: {
                                HStack(spacing: 6) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(t.cursorTitle)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(AeraPrism.textPrimary)
                                            .lineLimit(1)
                                        HStack(spacing: 5) {
                                            Text("EXPERIMENTAL")
                                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                                .foregroundColor(AeraPrism.amber)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(AeraPrism.amber.opacity(0.14), in: Capsule())
                                            Text(t.openCoreOnly)
                                                .font(.system(size: 10))
                                                .foregroundColor(AeraPrism.textSecondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(AeraPrism.textSecondary)
                                        .rotationEffect(.degrees(showPointerFeel ? 180 : 0))
                                        .animation(.easeOut(duration: 0.18), value: showPointerFeel)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Spacer(minLength: 4)

                            AeraPillToggle(isOn: $settings.pointerFeelEnabled)
                        }

                        if showPointerFeel {
                            VStack(alignment: .leading, spacing: 10) {
                                Divider().overlay(AeraPrism.border).padding(.top, 8).padding(.bottom, 2)

                                Picker("", selection: $settings.pointerCurveMode) {
                                    Text(t.modeCustomSpeed).tag(CursorCurveMode.windowsPrecision)
                                    Text(t.modeLinear).tag(CursorCurveMode.linear)
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()
                                .controlSize(.small)

                                if settings.pointerCurveMode == .windowsPrecision {
                                    sliderRow(
                                        title: t.trackpadSpeedSlider,
                                        valueText: String(format: "%.2f", settings.pointerSpeed),
                                        value: $settings.pointerSpeed,
                                        range: 0.0...3.0,
                                        step: 0.05
                                    )

                                    HStack(spacing: 6) {
                                        presetButton("0.5", value: 0.50)
                                        presetButton("0.88", value: 0.875)
                                        presetButton("1.5", value: 1.50)
                                        presetButton("2.5", value: 2.50)
                                    }
                                }

                                HStack {
                                    Text(t.nativeIOKitNote)
                                        .font(.system(size: 10))
                                        .foregroundColor(AeraPrism.textSecondary)
                                    Spacer()
                                    Button("Reset") { settings.resetPointerFeelDefaults() }
                                        .buttonStyle(.plain)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(AeraPrism.silver)
                                }
                            }
                        }
                    }
                }

                // Expandable Advanced Settings
                bentoCard(tint: nil) {
                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            showAdvanced.toggle()
                            onHeightChanged()
                        } label: {
                            HStack {
                                Text(t.advancedTitle)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(AeraPrism.textPrimary)
                                Spacer()
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(AeraPrism.textSecondary)
                                    .rotationEffect(.degrees(showAdvanced ? 180 : 0))
                                    .animation(.easeOut(duration: 0.18), value: showAdvanced)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if showAdvanced {
                            VStack(alignment: .leading, spacing: 10) {
                                Divider().overlay(AeraPrism.border).padding(.top, 8).padding(.bottom, 2)

                                sliderRow(
                                    title: t.doubleTapWindow,
                                    valueText: "\(Int(settings.doubleTapWindowMs)) ms",
                                    value: $settings.doubleTapWindowMs,
                                    range: 120...340,
                                    step: 10
                                )

                                sliderRow(
                                    title: t.dragThreshold,
                                    valueText: String(format: "%.1f pt", settings.dragStartDistancePt),
                                    value: $settings.dragStartDistancePt,
                                    range: 1.0...8.0,
                                    step: 0.5
                                )

                                sliderRow(
                                    title: t.holdToDrag,
                                    valueText: "\(Int(settings.holdToDragMs)) ms",
                                    value: $settings.holdToDragMs,
                                    range: 80...300,
                                    step: 10
                                )

                                HStack {
                                    Text(t.statsLine(trackpads: settings.connectedTrackpadCount, drags: settings.totalDragsCount))
                                        .font(.system(size: 10))
                                        .foregroundColor(AeraPrism.textSecondary)
                                    Spacer()
                                    Button("Reset") { settings.resetDefaults() }
                                        .buttonStyle(.plain)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(AeraPrism.silver)
                                }
                            }
                        }
                    }
                }

                // Check for Updates row
                HStack(spacing: 8) {
                    Button {
                        settings.checkForUpdates()
                    } label: {
                        HStack(spacing: 5) {
                            if case .checking = settings.updateState {
                                ProgressView()
                                    .controlSize(.mini)
                                    .scaleEffect(0.7)
                            } else {
                                Image(systemName: "arrow.down.circle")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            Text(t.checkForUpdates)
                                .font(.system(size: 11, weight: .medium))
                                .lineLimit(1)
                        }
                        .foregroundColor(AeraPrism.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AeraPrism.surface2, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(AeraPrism.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(settings.updateState == .checking)

                    Spacer(minLength: 4)

                    switch settings.updateState {
                    case .idle:
                        EmptyView()
                    case .checking:
                        Text(t.checkingUpdates)
                            .font(.system(size: 10.5))
                            .foregroundColor(AeraPrism.textSecondary)
                            .lineLimit(1)
                    case .upToDate(let v):
                        Label(t.upToDateText(v), systemImage: "checkmark.circle.fill")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(AeraPrism.emerald)
                            .lineLimit(1)
                    case .available(let v, let url):
                        Button { NSWorkspace.shared.open(url) } label: {
                            Text("\(t.updateAvailableText(v)) · \(t.downloadUpdateBtn)")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(Color.white)
                                .lineLimit(1)
                        }
                        .buttonStyle(.plain)
                    case .failed:
                        Text(t.updateCheckFailed)
                            .font(.system(size: 10.5))
                            .foregroundColor(AeraPrism.amber)
                            .lineLimit(1)
                    }
                }

                // Unified Footer Action Bar (matches LenSMC MenuBarPopoverView pixel-for-pixel)
                HStack(spacing: 7) {
                    Menu {
                        ForEach(AppLanguage.allCases) { lang in
                            Button {
                                settings.language = lang
                                onHeightChanged()
                            } label: {
                                if settings.language == lang {
                                    Label(lang.displayName, systemImage: "checkmark")
                                } else {
                                    Text(lang.displayName)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "globe")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(settings.language.shortCode)
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundColor(AeraPrism.textPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(AeraPrism.surface2, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(AeraPrism.border, lineWidth: 1))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    Button {
                        settings.setLaunchAtLogin(!settings.launchAtLogin)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: settings.launchAtLogin ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(settings.launchAtLogin ? AeraPrism.emerald : AeraPrism.textSecondary)
                            Text(t.launchAtLogin)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(AeraPrism.textPrimary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 8)
                        .background(AeraPrism.surface2, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(AeraPrism.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button(action: onReattachDevices) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(AeraPrism.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(AeraPrism.surface2, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(AeraPrism.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help(t.reloadTrackpadHelp)

                    Button(action: onQuit) {
                        Image(systemName: "power")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(AeraPrism.rose)
                            .frame(width: 30, height: 30)
                            .background(AeraPrism.rose.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(AeraPrism.rose.opacity(0.28), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help(t.quitBtn)
                }
            }
            .padding(14)
        .frame(width: 342)
        .modifier(AeraPopoverGlassModifier())
        .onChange(of: settings.isAccessibilityGranted) { _ in onHeightChanged() }
        .onChange(of: settings.isMacOSBuiltInDraggingEnabled) { _ in onHeightChanged() }
        .onChange(of: settings.pointerCurveMode) { _ in onHeightChanged() }
        .onChange(of: settings.updateState) { _ in onHeightChanged() }
    }

    @ViewBuilder
    private func bentoCard<Content: View>(tint: Color?, @ViewBuilder content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        content()
            .padding(.horizontal, 11)
            .padding(.vertical, 9.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                shape.fill(tint != nil ? tint!.opacity(0.10) : AeraPrism.surface)
            )
            .overlay(
                shape.strokeBorder(tint != nil ? tint!.opacity(0.32) : AeraPrism.border, lineWidth: 1)
            )
    }

    private func presetButton(_ label: String, value: Double) -> some View {
        let active = abs(settings.pointerSpeed - value) < 0.03
        return Button(label) {
            settings.pointerSpeed = value
        }
        .buttonStyle(.plain)
        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
        .foregroundColor(active ? .white : AeraPrism.textSecondary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(active ? Color.accentColor : AeraPrism.surface2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(active ? Color.clear : AeraPrism.border, lineWidth: 1)
        )
    }

    private func sliderRow(
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title)
                    .font(.system(size: 11.5))
                    .foregroundColor(AeraPrism.textPrimary)
                Spacer()
                Text(valueText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(AeraPrism.textSecondary)
            }
            Slider(value: value, in: range, step: step)
                .controlSize(.small)
                .tint(AeraPrism.silver)
        }
    }

    private var statusColor: Color {
        switch settings.liveStatus {
        case .disabled:
            return .gray
        case .waitingForPermission:
            return AeraPrism.amber
        case .idle:
            return AeraPrism.emerald
        case .armed:
            return AeraPrism.silver
        case .dragging:
            return Color.accentColor
        }
    }

    private var statusLabel: String {
        switch settings.liveStatus {
        case .disabled:
            return t.statusDisabled
        case .waitingForPermission:
            return t.statusWaitingPermission
        case .idle:
            return t.statusActive
        case .armed:
            return t.statusArmed
        case .dragging:
            return t.statusDragging
        }
    }
}
