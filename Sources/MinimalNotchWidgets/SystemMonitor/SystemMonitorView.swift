import SwiftUI

public struct SystemMonitorView: View {
    private let store: SystemMonitorStore

    public init(store: SystemMonitorStore) {
        self.store = store
    }

    private var cpuBaseColor: Color { Color(red: 0.34, green: 0.78, blue: 0.98) }
    private var memoryBaseColor: Color { Color(red: 0.66, green: 0.56, blue: 1.0) }
    private var gpuBaseColor: Color { Color(red: 0.30, green: 0.85, blue: 0.66) }

    public var body: some View {
        HStack(spacing: 10) {
            MetricCardView(
                title: "CPU",
                iconName: "cpu",
                valueText: SystemMonitorEngine.formatPercent(store.snapshot.cpu.total),
                ratio: store.snapshot.cpu.total,
                subtitle: "U \(SystemMonitorEngine.formatPercent(store.snapshot.cpu.user))  S \(SystemMonitorEngine.formatPercent(store.snapshot.cpu.system))",
                history: store.cpuHistory,
                tint: tintColor(for: store.snapshot.cpu.total, base: cpuBaseColor)
            )

            MetricCardView(
                title: "メモリ",
                iconName: "memorychip",
                valueText: SystemMonitorEngine.formatPercent(store.snapshot.memory.usageRatio),
                ratio: store.snapshot.memory.usageRatio,
                subtitle: SystemMonitorEngine.formatMemorySummary(
                    usedBytes: store.snapshot.memory.usedBytes,
                    totalBytes: store.snapshot.memory.totalBytes
                ),
                history: store.memoryHistory,
                tint: tintColor(for: store.snapshot.memory.usageRatio, base: memoryBaseColor)
            )

            MetricCardView(
                title: "GPU",
                iconName: "display",
                valueText: store.snapshot.gpuUsage.map { SystemMonitorEngine.formatPercent($0) } ?? "--",
                ratio: store.snapshot.gpuUsage ?? 0,
                subtitle: gpuSubtitle,
                history: store.gpuHistory,
                tint: tintColor(for: store.snapshot.gpuUsage ?? 0, base: gpuBaseColor)
            )
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    private var gpuSubtitle: String {
        if let bytes = store.snapshot.gpuInUseMemoryBytes {
            return "VRAM \(SystemMonitorEngine.formatMemory(bytes: bytes))"
        }
        return store.snapshot.gpuUsage == nil ? "取得不可" : "稼働中"
    }

    private func tintColor(for ratio: Double, base: Color) -> Color {
        switch SystemMonitorEngine.severity(for: ratio) {
        case .normal: base
        case .elevated: Color(red: 1.0, green: 0.72, blue: 0.28)
        case .high: Color(red: 1.0, green: 0.38, blue: 0.36)
        }
    }
}

private struct MetricCardView: View {
    let title: String
    let iconName: String
    let valueText: String
    let ratio: Double
    let subtitle: String
    let history: [Double]
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Image(systemName: iconName)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                Spacer(minLength: 2)
                Text(valueText)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }

            MetricSparklineView(values: history, tint: tint)
                .frame(height: 28)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(0.10))
                    Capsule()
                        .fill(tint)
                        .frame(width: max(0, proxy.size.width * min(1, max(0, ratio))))
                        .animation(.easeOut(duration: 0.25), value: ratio)
                }
            }
            .frame(height: 3.5)

            Text(subtitle)
                .font(.system(size: 10, weight: .regular, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.58))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 11))
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .strokeBorder(.white.opacity(0.08), lineWidth: 0.5)
        )
    }
}

private struct MetricSparklineView: View {
    let values: [Double]
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height

            if values.count >= 2 && width > 0 && height > 0 {
                let points = sparklinePoints(width: width, height: height)

                Path { path in
                    path.move(to: CGPoint(x: points[0].x, y: height))
                    for point in points {
                        path.addLine(to: point)
                    }
                    path.addLine(to: CGPoint(x: points[points.count - 1].x, y: height))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [tint.opacity(0.28), tint.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Path { path in
                    path.move(to: points[0])
                    for point in points.dropFirst() {
                        path.addLine(to: point)
                    }
                }
                .stroke(tint, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            } else {
                // サンプル蓄積前の控えめなベースライン
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height - 1))
                    path.addLine(to: CGPoint(x: width, y: height - 1))
                }
                .stroke(.white.opacity(0.10), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
        }
    }

    private func sparklinePoints(width: CGFloat, height: CGFloat) -> [CGPoint] {
        let step = width / CGFloat(max(1, values.count - 1))
        let topPadding: CGFloat = 2
        let usableHeight = max(1, height - topPadding * 2)

        return values.enumerated().map { index, value in
            let clamped = min(1, max(0, value))
            let x = CGFloat(index) * step
            let y = topPadding + usableHeight * (1 - CGFloat(clamped))
            return CGPoint(x: x, y: y)
        }
    }
}
