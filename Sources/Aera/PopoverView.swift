import SwiftUI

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
            // Header with custom A icon + status + master toggle
            HStack(spacing: 11) {
                AeraIconView(size: 36)
                    .shadow(color: .black.opacity(0.28), radius: 6, y: 2)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Aera")
                        .font(.system(size: 14.5, weight: .semibold))
                    HStack(spacing: 5) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 7, height: 7)
                        Text(statusLabel)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Toggle("", isOn: $settings.isEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
            }

            // Accessibility permission banner
            if !settings.isAccessibilityGranted {
                glassCard(tint: .orange) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "lock.shield.fill")
                                .foregroundStyle(.orange)
                                .font(.system(size: 13))
                            Text(t.accessibilityBanner)
                                .font(.system(size: 11.5))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button(action: onOpenAccessibilitySettings) {
                            Label(t.openAccessibilityBtn, systemImage: "arrow.up.right.square")
                                .font(.system(size: 11.5, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
            }

            // Built-in macOS Dragging conflict warning
            if settings.isMacOSBuiltInDraggingEnabled {
                glassCard(tint: .yellow) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.yellow)
                                .font(.system(size: 13))
                            Text(t.builtInDragWarning)
                                .font(.system(size: 11.5))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button(action: onOpenTrackpadSettings) {
                            Text(t.openTrackpadOptionsBtn)
                                .font(.system(size: 11, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            // Live touch sensor telemetry pill
            glassCard(tint: settings.liveTouchCount > 0 ? Color(red: 0.831, green: 0.831, blue: 0.847) : nil) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(settings.liveTouchCount > 0 ? Color(red: 0.957, green: 0.957, blue: 0.961) : Color.secondary.opacity(0.4))
                        .frame(width: 8, height: 8)
                    Text(t.touchCountLabel(settings.liveTouchCount))
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    Spacer()
                    Text(settings.activeTouchSource.isEmpty ? t.waitingForTouch : settings.activeTouchSource)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }

            // Windows Precision Mode card
            glassCard(tint: nil) {
                Toggle(isOn: $settings.preventAccidentalClick) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.windowsModeTitle)
                            .font(.system(size: 12.5, weight: .medium))
                        Text(t.windowsModeSub)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }

            // Bonus: Windows Precision Cursor (Experimental · OpenCore only)
            glassCard(tint: settings.pointerFeelEnabled ? Color(red: 0.831, green: 0.831, blue: 0.847) : nil) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        Button {
                            showPointerFeel.toggle()
                            onHeightChanged()
                        } label: {
                            HStack(spacing: 6) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(t.cursorTitle)
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    HStack(spacing: 5) {
                                        Text("EXPERIMENTAL")
                                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(.orange)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(
                                                Capsule()
                                                    .fill(Color.orange.opacity(0.16))
                                            )
                                        Text(t.openCoreOnly)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .rotationEffect(.degrees(showPointerFeel ? 180 : 0))
                                    .animation(.easeOut(duration: 0.18), value: showPointerFeel)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Spacer(minLength: 4)

                        Toggle("", isOn: $settings.pointerFeelEnabled)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .labelsHidden()
                    }

                    if showPointerFeel {
                        VStack(alignment: .leading, spacing: 10) {
                            Divider()
                                .padding(.top, 8)
                                .padding(.bottom, 2)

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
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Reset") {
                                    settings.resetPointerFeelDefaults()
                                }
                                .buttonStyle(.link)
                                .font(.system(size: 11))
                            }
                        }
                    }
                }
            }

            // Expandable Advanced Settings — always expands cleanly DOWNWARD!
            glassCard(tint: nil) {
                VStack(alignment: .leading, spacing: 0) {
                    Button {
                        showAdvanced.toggle()
                        onHeightChanged()
                    } label: {
                        HStack {
                            Text(t.advancedTitle)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(showAdvanced ? 180 : 0))
                                .animation(.easeOut(duration: 0.18), value: showAdvanced)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if showAdvanced {
                        VStack(alignment: .leading, spacing: 10) {
                            Divider()
                                .padding(.top, 8)
                                .padding(.bottom, 2)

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
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Reset") {
                                    settings.resetDefaults()
                                }
                                .buttonStyle(.link)
                                .font(.system(size: 11))
                            }
                        }
                    }
                }
            }

            // Check for Updates row (all 6 languages)
            HStack(spacing: 8) {
                Button {
                    settings.checkForUpdates()
                } label: {
                    HStack(spacing: 5) {
                        if case .checking = settings.updateState {
                            ProgressView()
                                .controlSize(.mini)
                                .scaleEffect(0.75)
                        } else {
                            Image(systemName: "arrow.down.circle")
                                .font(.system(size: 11, weight: .medium))
                        }
                        Text(t.checkForUpdates)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(settings.updateState == .checking)

                Spacer(minLength: 4)

                switch settings.updateState {
                case .idle:
                    Text("v\(settings.currentAppVersion)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                case .checking:
                    Text(t.checkingUpdates)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                case .upToDate(let v):
                    Label(t.upToDateText(v), systemImage: "checkmark.circle.fill")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.green)
                        .lineLimit(1)
                case .available(let v, let url):
                    Button {
                        NSWorkspace.shared.open(url)
                    } label: {
                        Text("\(t.updateAvailableText(v)) · \(t.downloadUpdateBtn)")
                            .font(.system(size: 10.5, weight: .semibold))
                            .lineLimit(1)
                    }
                    .buttonStyle(.link)
                case .failed:
                    Text(t.updateCheckFailed)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                }
            }

            // Footer row: Launch at Login + Language menu + Reload + Quit
            HStack(spacing: 6) {
                Toggle(t.launchAtLogin, isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.setLaunchAtLogin($0) }
                ))
                .toggleStyle(.checkbox)
                .font(.system(size: 11.5))

                Spacer()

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
                    Text(settings.language.shortCode)
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                }
                .menuStyle(.borderedButton)
                .controlSize(.small)
                .fixedSize()

                Button(action: onReattachDevices) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(t.reloadTrackpadHelp)

                Button(t.quitBtn) {
                    onQuit()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(width: 332)
        .onChange(of: settings.isAccessibilityGranted) { _ in onHeightChanged() }
        .onChange(of: settings.isMacOSBuiltInDraggingEnabled) { _ in onHeightChanged() }
        .onChange(of: settings.pointerCurveMode) { _ in onHeightChanged() }
        .onChange(of: settings.updateState) { _ in onHeightChanged() }
    }

    @ViewBuilder
    private func glassCard<Content: View>(tint: Color?, @ViewBuilder content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        content()
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                shape.fill(
                    tint != nil
                        ? tint!.opacity(0.14)
                        : Color.primary.opacity(0.06)
                )
            )
            .overlay(
                shape.strokeBorder(
                    tint != nil
                        ? tint!.opacity(0.28)
                        : Color.white.opacity(0.14),
                    lineWidth: 0.75
                )
            )
    }

    private func presetButton(_ label: String, value: Double) -> some View {
        Button(label) {
            settings.pointerSpeed = value
        }
        .buttonStyle(.bordered)
        .controlSize(.mini)
        .frame(maxWidth: .infinity)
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
                Spacer()
                Text(valueText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range, step: step)
                .controlSize(.small)
        }
    }

    private var statusColor: Color {
        switch settings.liveStatus {
        case .disabled:
            return .gray
        case .waitingForPermission:
            return .orange
        case .idle:
            return .green
        case .armed:
            return Color(red: 0.831, green: 0.831, blue: 0.847) // brushed silver #D4D4D8
        case .dragging:
            return Color(red: 1.000, green: 1.000, blue: 1.000) // platinum white #FFFFFF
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
