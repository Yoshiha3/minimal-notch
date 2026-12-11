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
                accent: CaelestiaPalette.accentColor(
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
                accent: CaelestiaPalette.accentColor(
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
                accent: CaelestiaPalette.accentColor(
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
        .padding(.top, 2)
        .padding(.bottom, 14)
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
        return CaelestiaPalette.accentColor(
            severity: SystemMonitorEngine.batterySeverity(for: battery),
            base: CaelestiaPalette.battery
        )
    }

    private var isBatteryPillHighlighted: Bool {
        guard let battery = store.snapshot.battery else { return false }
        return battery.state == .charging || SystemMonitorEngine.batterySeverity(for: battery) != .normal
    }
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
        CaelestiaSurfaceCard(accent: accent) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(CaelestiaPalette.onSurfaceVariant)
                    .lineLimit(1)

                CaelestiaOpenArcGauge(
                    valueText: valueText,
                    iconName: iconName,
                    ratio: ratio,
                    accent: accent,
                    diameter: 56,
                    lineWidth: 5.5,
                    valueFontSize: 14,
                    iconFontSize: 10.5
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
                            ? accent.opacity(0.18)
                            : CaelestiaPalette.surfaceContainerHigh,
                        in: Capsule()
                    )
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
