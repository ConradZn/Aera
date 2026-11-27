import SwiftUI

struct PopoverView: View {
    @ObservedObject var settings: SettingsStore
    let onOpenAccessibilitySettings: () -> Void
    let onOpenTrackpadSettings: () -> Void
    let onReattachDevices: () -> Void
    let onQuit: () -> Void

    @State private var showAdvanced: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(statusColor.opacity(0.16))
                        .frame(width: 34, height: 34)
                    Image(systemName: statusIconName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(statusColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("SnapDrag")
                        .font(.system(size: 14, weight: .semibold))
                    HStack(spacing: 5) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 7, height: 7)
                        Text(statusLabel)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                Toggle("", isOn: $settings.isEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
            }

            // Accessibility permission banner
            if !settings.isAccessibilityGranted {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "lock.shield.fill")
                            .foregroundColor(.orange)
                            .font(.system(size: 13))
                        Text("Chybí oprávnění Zpřístupnění (Accessibility). Bez něj nemůže SnapDrag přepínat pohyb na tažení.")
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
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.orange.opacity(0.12))
                )
            }

            // Built-in macOS Dragging conflict warning
            if settings.isMacOSBuiltInDraggingEnabled {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.yellow)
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
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.yellow.opacity(0.12))
                )
            }

            // Live touch sensor telemetry bar (instantly confirms trackpad signal!)
            HStack(spacing: 8) {
                Circle()
                    .fill(settings.liveTouchCount > 0 ? Color.green : Color.secondary.opacity(0.35))
                    .frame(width: 8, height: 8)
                Text("Dotyk: \(settings.liveTouchCount) prstů")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                Spacer()
                Text(settings.activeTouchSource)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )

            Divider()

            // Main Windows Precision Mode toggle
            VStack(alignment: .leading, spacing: 4) {
                Toggle(isOn: $settings.preventAccidentalClick) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Windows režim (bez nechtěného kliku)")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("První klepnutí neotevře odkaz ani tlačítko před tažením")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }

            // Advanced tuning disclosure
            DisclosureGroup(isExpanded: $showAdvanced) {
                VStack(alignment: .leading, spacing: 10) {
                    sliderRow(
                        title: "Okno pro double-tap",
                        valueText: "\(Int(settings.doubleTapWindowMs)) ms",
                        value: $settings.doubleTapWindowMs,
                        range: 120...320,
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
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("Reset") {
                            settings.resetDefaults()
                        }
                        .buttonStyle(.link)
                        .font(.system(size: 11))
                    }
                }
                .padding(.top, 6)
            } label: {
                Text("Doladění citlivosti")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.primary)
            }

            Divider()

            // Launch at Login + Footer
            HStack {
                Toggle("Spustit po přihlášení", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.setLaunchAtLogin($0) }
                ))
                .toggleStyle(.checkbox)
                .font(.system(size: 12))

                Spacer()
            }

            HStack {
                Button(action: onReattachDevices) {
                    Label("Znovu načíst trackpad", systemImage: "arrow.clockwise")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)

                Spacer()

                Button("Ukončit") {
                    onQuit()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 310)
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
                    .foregroundColor(.secondary)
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
            return .purple
        }
    }

    private var statusIconName: String {
        switch settings.liveStatus {
        case .disabled:
            return "hand.tap"
        case .waitingForPermission:
            return "exclamationmark.shield"
        case .idle:
            return "hand.tap.fill"
        case .armed:
            return "hand.point.up.left.fill"
        case .dragging:
            return "hand.draw.fill"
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
