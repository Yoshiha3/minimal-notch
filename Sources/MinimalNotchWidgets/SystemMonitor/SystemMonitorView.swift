import SwiftUI

public struct SystemMonitorView: View {
    private let store: SystemMonitorStore

    public init(store: SystemMonitorStore) {
        self.store = store
    }

    public var body: some View {
        HStack(spacing: 8) {
            CaelestiaGaugeCard(
                title: "CPU",
                iconName: "cpu",
                valueText: SystemMonitorEngine.formatPercent(store.snapshot.cpu.total),
                ratio: store.snapshot.cpu.total,
                subtitle: "U \(SystemMonitorEngine.formatPercent(store.snapshot.cpu.user)) · S \(SystemMonitorEngine.formatPercent(store.snapshot.cpu.system))",
                accent: accentColor(
                    severity: SystemMonitorEngine.severity(for: store.snapshot.cpu.total),
                    base: CaelestiaPalette.primary
                ),
                isHighlightedPill: SystemMonitorEngine.severity(for: store.snapshot.cpu.total) != .normal
            )

            CaelestiaGaugeCard(
                title: "メモリ",
                iconName: "memorychip",
                valueText: SystemMonitorEngine.formatPercent(store.snapshot.memory.usageRatio),
                ratio: store.snapshot.memory.usageRatio,
                subtitle: SystemMonitorEngine.formatMemorySummary(
                    usedBytes: store.snapshot.memory.usedBytes,
                    totalBytes: store.snapshot.memory.totalBytes
                ),
                accent: accentColor(
                    severity: SystemMonitorEngine.severity(for: store.snapshot.memory.usageRatio),
                    base: CaelestiaPalette.secondary
                ),
                isHighlightedPill: SystemMonitorEngine.severity(for: store.snapshot.memory.usageRatio) != .normal
            )

            CaelestiaGaugeCard(
                title: "GPU",
                iconName: "display",
                valueText: store.snapshot.gpuUsage.map { SystemMonitorEngine.formatPercent($0) } ?? "--",
                ratio: store.snapshot.gpuUsage ?? 0,
                subtitle: gpuSubtitle,
                accent: accentColor(
                    severity: SystemMonitorEngine.severity(for: store.snapshot.gpuUsage ?? 0),
                    base: CaelestiaPalette.tertiary
                ),
                isHighlightedPill: SystemMonitorEngine.severity(for: store.snapshot.gpuUsage ?? 0) != .normal
            )

            CaelestiaGaugeCard(
                title: "バッテリー",
                iconName: SystemMonitorEngine.batteryIconName(for: store.snapshot.battery),
                valueText: batteryValueText,
                ratio: store.snapshot.battery?.levelRatio ?? 0,
                subtitle: SystemMonitorEngine.formatBatterySubtitle(for: store.snapshot.battery),
                accent: batteryAccent,
                isHighlightedPill: isBatteryPillHighlighted
            )
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
    }

    private var gpuSubtitle: String {
        if let bytes = store.snapshot.gpuInUseMemoryBytes {
            return "VRAM \(SystemMonitorEngine.formatMemory(bytes: bytes))"
        }
        return store.snapshot.gpuUsage == nil ? "取得不可" : "稼働中"
    }

    private var batteryValueText: String {
        guard let battery = store.snapshot.battery else { return "--" }
        return "\(battery.levelPercent)%"
    }

    private var batteryAccent: Color {
        guard let battery = store.snapshot.battery else {
            return CaelestiaPalette.battery
        }
        return accentColor(
            severity: SystemMonitorEngine.batterySeverity(for: battery),
            base: CaelestiaPalette.battery
        )
    }

    private var isBatteryPillHighlighted: Bool {
        guard let battery = store.snapshot.battery else { return false }
        return battery.state == .charging || SystemMonitorEngine.batterySeverity(for: battery) != .normal
    }

    private func accentColor(severity: MetricSeverity, base: Color) -> Color {
        switch severity {
        case .normal: base
        case .elevated: CaelestiaPalette.warning
        case .high: CaelestiaPalette.error
        }
    }
}

private enum CaelestiaPalette {
    // Material Design 3 dark tonal surface hierarchy inspired by Caelestia Shell
    static let surfaceContainer = Color(red: 0.105, green: 0.100, blue: 0.140)
    static let surfaceContainerHigh = Color(red: 0.160, green: 0.152, blue: 0.212)
    static let onSurface = Color(red: 0.935, green: 0.922, blue: 0.975)
    static let onSurfaceVariant = Color(red: 0.675, green: 0.655, blue: 0.755)

    // Material You pastel tonal accents
    static let primary = Color(red: 0.72, green: 0.77, blue: 1.00)
    static let secondary = Color(red: 0.87, green: 0.72, blue: 1.00)
    static let tertiary = Color(red: 0.56, green: 0.90, blue: 0.80)
    static let battery = Color(red: 0.66, green: 0.91, blue: 0.65)
    static let warning = Color(red: 0.98, green: 0.79, blue: 0.45)
    static let error = Color(red: 1.00, green: 0.66, blue: 0.63)
}

private struct CaelestiaGaugeCard: View {
    let title: String
    let iconName: String
    let valueText: String
    let ratio: Double
    let subtitle: String
    let accent: Color
    let isHighlightedPill: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(CaelestiaPalette.onSurfaceVariant)
                .lineLimit(1)

            CaelestiaOpenArcGauge(
                valueText: valueText,
                iconName: iconName,
                ratio: ratio,
                accent: accent
            )

            Text(subtitle)
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(
                    isHighlightedPill
                        ? accent
                        : CaelestiaPalette.onSurfaceVariant
                )
                .lineLimit(1)
                .minimumScaleFactor(0.76)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity)
                .background(
                    isHighlightedPill
                        ? accent.opacity(0.14)
                        : CaelestiaPalette.surfaceContainerHigh,
                    in: Capsule()
                )
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(CaelestiaPalette.surfaceContainer)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [accent.opacity(0.08), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(CaelestiaPalette.onSurface.opacity(0.06), lineWidth: 0.5)
        )
    }
}

private struct CaelestiaOpenArcGauge: View {
    private static let arcFraction: CGFloat = 250.0 / 360.0
    private static let startAngleDegrees: Double = 145.0
    private static let lineWidth: CGFloat = 6.0
    private static let diameter: CGFloat = 60.0

    let valueText: String
    let iconName: String
    let ratio: Double
    let accent: Color

    private var clampedRatio: CGFloat {
        CGFloat(min(1, max(0, ratio)))
    }

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: Self.arcFraction)
                .stroke(
                    CaelestiaPalette.surfaceContainerHigh,
                    style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(Self.startAngleDegrees))

            if clampedRatio > 0.005 {
                Circle()
                    .trim(from: 0, to: Self.arcFraction * clampedRatio)
                    .stroke(
                        accent,
                        style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(Self.startAngleDegrees))
                    .shadow(color: accent.opacity(0.28), radius: 3)
                    .animation(.spring(response: 0.45, dampingFraction: 0.82), value: clampedRatio)
            }

            Text(valueText)
                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(CaelestiaPalette.onSurface)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .offset(y: -2)

            Image(systemName: iconName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accent)
                .offset(y: Self.diameter / 2 - 4)
        }
        .frame(width: Self.diameter, height: Self.diameter)
        .padding(.vertical, 1)
    }
}
