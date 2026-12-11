import SwiftUI

public struct ThemeSwitcherView: View {
    private let store: ThemeSwitcherStore

    public init(store: ThemeSwitcherStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 8) {
            headerBar

            VStack(spacing: 7) {
                familyRow(family: .catppuccin)
                familyRow(family: .rosePine)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 2)
        .padding(.bottom, 12)
    }

    private var headerBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                ForEach(ThemeTarget.allCases) { target in
                    targetToggleChip(for: target)
                }

                if store.enabledTargets.contains(.chrome) || store.hasAppliedChromePolicy {
                    Button {
                        store.resetChromePolicy()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 8.5, weight: .semibold))
                            Text("Chrome解除")
                                .font(.system(size: 9, weight: .medium, design: .rounded))
                        }
                        .foregroundStyle(CaelestiaPalette.onNotchVariant)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(CaelestiaPalette.notchControlSurface, in: Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isApplying)
                    .help("Chrome の BrowserThemeColor ポリシーを削除して元に戻す")
                }
            }

            Spacer(minLength: 4)

            statusLabel
        }
        .frame(height: 20)
    }

    private func targetToggleChip(for target: ThemeTarget) -> some View {
        let isEnabled = store.enabledTargets.contains(target)
        let accentColor = CaelestiaPalette.primary
        let foregroundColor = isEnabled
            ? (CaelestiaPalette.isLightCardSurface ? CaelestiaPalette.onNotch : accentColor)
            : CaelestiaPalette.onNotchVariant.opacity(0.65)
        return Button {
            store.toggleTarget(target)
        } label: {
            HStack(spacing: 3.5) {
                Image(systemName: isEnabled ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 9, weight: .semibold))
                Text(target.displayName)
                    .font(.system(size: 9.5, weight: isEnabled ? .semibold : .medium, design: .rounded))
            }
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                isEnabled
                    ? accentColor.opacity(CaelestiaPalette.isLightCardSurface ? 0.32 : 0.16)
                    : CaelestiaPalette.notchControlSurface.opacity(0.75),
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(isEnabled ? accentColor.opacity(0.55) : .clear, lineWidth: 0.6)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("\(target.displayName) へのテーマ適用を切り替え")
    }

    @ViewBuilder
    private var statusLabel: some View {
        if store.isApplying {
            HStack(spacing: 4) {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.6)
                    .frame(width: 11, height: 11)
                Text("適用中...")
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundStyle(CaelestiaPalette.onNotchVariant)
            }
        } else if let summary = store.statusSummary {
            HStack(spacing: 4) {
                Circle()
                    .fill(statusColor(for: summary.level))
                    .frame(width: 5, height: 5)
                Text(summary.text)
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundStyle(
                        summary.level == .success
                            ? CaelestiaPalette.onNotchVariant
                            : statusColor(for: summary.level)
                    )
                    .lineLimit(1)
            }
        } else {
            Text("クリックで一括切替")
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(CaelestiaPalette.onNotchVariant.opacity(0.8))
        }
    }

    private func statusColor(for level: ThemeStatusSummary.Level) -> Color {
        switch level {
        case .success: CaelestiaPalette.battery
        case .warning: CaelestiaPalette.warning
        case .error: CaelestiaPalette.error
        }
    }

    private func familyRow(family: ThemeFamily) -> some View {
        let presets = ThemePreset.presets(in: family)
        return VStack(alignment: .leading, spacing: 4) {
            Text(family.displayName)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(CaelestiaPalette.onNotchVariant)
                .padding(.horizontal, 2)

            HStack(spacing: 7) {
                ForEach(presets) { preset in
                    ThemePresetCard(
                        preset: preset,
                        isSelected: store.selectedThemeID == preset.id,
                        onSelect: { store.selectTheme(preset) }
                    )
                }
            }
        }
    }
}

private struct ThemePresetCard: View {
    let preset: ThemePreset
    let isSelected: Bool
    let onSelect: () -> Void

    private var accentColor: Color {
        preset.notchPalette.primary.color
    }

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 4) {
                    Image(systemName: preset.appearance.iconName)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(preset.previewText.color.opacity(0.75))

                    Text(preset.shortName)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(preset.previewText.color)
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(accentColor)
                    }
                }

                HStack(spacing: 5) {
                    ForEach(Array(preset.previewSwatches.enumerated()), id: \.offset) { _, swatch in
                        Circle()
                            .fill(swatch.color)
                            .frame(width: 9, height: 9)
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(preset.previewBase.color)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isSelected ? accentColor : preset.previewText.color.opacity(0.14),
                        lineWidth: isSelected ? 1.6 : 0.7
                    )
            )
            .shadow(
                color: isSelected ? accentColor.opacity(0.28) : .clear,
                radius: 4
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .help("\(preset.displayName) (\(preset.appearance.label)) に切り替え")
    }
}
