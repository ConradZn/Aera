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

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            // Header with custom S icon + status + master toggle
            HStack(spacing: 11) {
                CustomSIconView(size: 36)
                    .shadow(color: .black.opacity(0.28), radius: 6, y: 2)

                VStack(alignment: .leading, spacing: 2) {
                    Text("SnapDrag")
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
                            Text("Chybí oprávnění Zpřístupnění (Accessibility). Bez něj nemůže SnapDrag převádět pohyb na tažení.")
                                .font(.system(size: 11.5))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button(action: onOpenAccessibilitySettings) {
                            Label("Otevřít Nastavení → Zpřístupnění", systemImage: "arrow.up.right.square")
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
                            Text("Vestavěné „Přetahování trackpadem“ v macOS je zapnuté — vypni ho pro nulové zpoždění.")
                                .font(.system(size: 11.5))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button(action: onOpenTrackpadSettings) {
                            Text("Otevřít Volby trackpadu")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            // Live touch sensor telemetry pill
            glassCard(tint: settings.liveTouchCount > 0 ? .green : nil) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(settings.liveTouchCount > 0 ? Color.green : Color.secondary.opacity(0.4))
                        .frame(width: 8, height: 8)
                    Text("Dotyk: \(settings.liveTouchCount) prstů")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    Spacer()
                    Text(settings.activeTouchSource)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }

            // Windows Precision Mode card
            glassCard(tint: nil) {
                Toggle(isOn: $settings.preventAccidentalClick) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Windows režim (bez nechtěného kliku)")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("První klepnutí neotevře odkaz ani tlačítko před tažením")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }

            // Bonus: Windows Precision Cursor Feel (OpenCore / Trackpad)
            glassCard(tint: settings.pointerFeelEnabled ? .purple : nil) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        Button {
                            showPointerFeel.toggle()
                            onHeightChanged()
                        } label: {
                            HStack(spacing: 6) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Windows Precision kurzor")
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
                                        Text("Jen OpenCore")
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
                                Text("Vlastní rychlost").tag(CursorCurveMode.windowsPrecision)
                                Text("Lineární (0.0)").tag(CursorCurveMode.linear)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .controlSize(.small)

                            if settings.pointerCurveMode == .windowsPrecision {
                                sliderRow(
                                    title: "Rychlost & křivka trackpadu",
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
                                Text("Nativní IOKit • Externí myš beze změny")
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
                            Text("Doladění citlivosti")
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
                                title: "Okno pro double-tap",
                                valueText: "\(Int(settings.doubleTapWindowMs)) ms",
                                value: $settings.doubleTapWindowMs,
                                range: 120...340,
                                step: 10
                            )

                            sliderRow(
                                title: "Práh pohybu pro start tažení",
                                valueText: String(format: "%.1f pt", settings.dragStartDistancePt),
                                value: $settings.dragStartDistancePt,
                                range: 1.0...8.0,
                                step: 0.5
                            )

                            sliderRow(
                                title: "Podržení pro start bez pohybu",
                                valueText: "\(Int(settings.holdToDragMs)) ms",
                                value: $settings.holdToDragMs,
                                range: 80...300,
                                step: 10
                            )

                            HStack {
                                Text("Trackpady: \(settings.connectedTrackpadCount) • Tažení: \(settings.totalDragsCount)")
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

            // Footer row: Launch at Login + Reload + Quit
            HStack(spacing: 8) {
                Toggle("Po přihlášení", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.setLaunchAtLogin($0) }
                ))
                .toggleStyle(.checkbox)
                .font(.system(size: 11.5))

                Spacer()

                Button(action: onReattachDevices) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Znovu načíst trackpad")

                Button("Ukončit") {
                    onQuit()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(width: 326)
        .onChange(of: settings.isAccessibilityGranted) { _ in onHeightChanged() }
        .onChange(of: settings.isMacOSBuiltInDraggingEnabled) { _ in onHeightChanged() }
        .onChange(of: settings.pointerCurveMode) { _ in onHeightChanged() }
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
            return .blue
        case .dragging:
            return Color(red: 1.0, green: 0.2, blue: 0.47)
        }
    }

    private var statusLabel: String {
        switch settings.liveStatus {
        case .disabled:
            return "Pozastaveno"
        case .waitingForPermission:
            return "Čeká na Zpřístupnění"
        case .idle:
            return "Aktivní • 0 ms zpoždění puštění"
        case .armed:
            return "Připraveno na 2. dotyk…"
        case .dragging:
            return "Tažení aktivní"
        }
    }
}
