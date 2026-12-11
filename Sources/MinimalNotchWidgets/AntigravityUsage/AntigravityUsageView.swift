import SwiftUI

public struct AntigravityUsageView: View {
    private let store: AntigravityUsageStore

    public init(store: AntigravityUsageStore) {
        self.store = store
    }

    private static let placeholderGroups: [AntigravityModelGroup] = [
        AntigravityModelGroup(
            id: "placeholder-gemini",
            rawName: "Gemini Models",
            displayName: "Gemini",
            buckets: [
                AntigravityQuotaBucket(id: "p-g-5h", window: .fiveHour, remainingFraction: 0),
                AntigravityQuotaBucket(id: "p-g-weekly", window: .weekly, remainingFraction: 0),
            ]
        ),
        AntigravityModelGroup(
            id: "placeholder-claude",
            rawName: "Claude and GPT models",
            displayName: "Claude / GPT",
            buckets: [
                AntigravityQuotaBucket(id: "p-c-5h", window: .fiveHour, remainingFraction: 0),
                AntigravityQuotaBucket(id: "p-c-weekly", window: .weekly, remainingFraction: 0),
            ]
        ),
    ]

    public var body: some View {
        VStack(spacing: 6) {
            statusHeader
                .frame(height: 18)

            HStack(spacing: 8) {
                let groups = store.snapshot?.groups ?? Self.placeholderGroups
                let isPlaceholder = store.snapshot == nil

                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    AntigravityGroupCard(
                        group: group,
                        baseAccent: index == 0 ? CaelestiaPalette.primary : CaelestiaPalette.secondary,
                        now: store.now,
                        isPlaceholder: isPlaceholder
                    )
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
    }

    private var statusHeader: some View {
        HStack(spacing: 6) {
            if store.isRefreshing {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.65)
                    .frame(width: 12, height: 12)
                Text(store.snapshot == nil ? "使用状況を取得中..." : "更新中...")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(CaelestiaPalette.onSurfaceVariant)
            } else if let errorMessage = store.errorMessage {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(CaelestiaPalette.warning)
                Text(errorMessage)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(CaelestiaPalette.warning)
                    .lineLimit(1)
            } else if let lastUpdatedAt = store.lastUpdatedAt {
                Circle()
                    .fill(CaelestiaPalette.battery)
                    .frame(width: 5, height: 5)
                Text("残量表示 · \(AntigravityUsageEngine.formatUpdatedTime(lastUpdatedAt)) 更新")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(CaelestiaPalette.onSurfaceVariant)
            } else {
                Text("Antigravity クォータ")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(CaelestiaPalette.onSurfaceVariant)
            }

            Spacer(minLength: 4)

            Button {
                store.refresh()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 9, weight: .semibold))
                    Text("更新")
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(
                    store.isRefreshing
                        ? CaelestiaPalette.onSurfaceVariant.opacity(0.5)
                        : CaelestiaPalette.onSurface
                )
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(CaelestiaPalette.surfaceContainerHigh, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(store.isRefreshing)
        }
        .padding(.horizontal, 2)
    }
}

private struct AntigravityGroupCard: View {
    let group: AntigravityModelGroup
    let baseAccent: Color
    let now: Date
    let isPlaceholder: Bool

    var body: some View {
        CaelestiaSurfaceCard(accent: baseAccent) {
            VStack(spacing: 5) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(baseAccent)
                        .frame(width: 5.5, height: 5.5)
                    Text(group.displayName)
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(CaelestiaPalette.onSurface)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 2)

                HStack(spacing: 8) {
                    ForEach(group.buckets) { bucket in
                        let severity = isPlaceholder
                            ? .normal
                            : AntigravityUsageEngine.severity(forRemainingFraction: bucket.remainingFraction)
                        let accent = CaelestiaPalette.accentColor(severity: severity, base: baseAccent)
                        let isHighlighted = !isPlaceholder && severity != .normal

                        VStack(spacing: 3) {
                            Text(AntigravityUsageEngine.windowLabel(for: bucket.window))
                                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                                .foregroundStyle(CaelestiaPalette.onSurfaceVariant)
                                .lineLimit(1)

                            CaelestiaOpenArcGauge(
                                valueText: isPlaceholder ? "--" : "\(bucket.remainingPercent)%",
                                iconName: AntigravityUsageEngine.windowIconName(for: bucket.window),
                                ratio: isPlaceholder ? 0 : bucket.remainingFraction,
                                accent: accent,
                                diameter: 52,
                                lineWidth: 5.5,
                                valueFontSize: 13.5,
                                iconFontSize: 10
                            )

                            Text(
                                isPlaceholder
                                    ? "--"
                                    : AntigravityUsageEngine.formatResetCountdown(
                                        resetTime: bucket.resetTime,
                                        now: now,
                                        remainingFraction: bucket.remainingFraction
                                    )
                            )
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(
                                isHighlighted
                                    ? accent
                                    : CaelestiaPalette.onSurfaceVariant
                            )
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .frame(maxWidth: .infinity)
                            .background(
                                isHighlighted
                                    ? accent.opacity(0.18)
                                    : CaelestiaPalette.surfaceContainerHigh,
                                in: Capsule()
                            )
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
