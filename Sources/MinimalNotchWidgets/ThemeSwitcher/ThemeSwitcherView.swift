import SwiftUI

public struct ThemeSwitcherView: View {
    private static let appTargets: [ThemeTarget] = [.ghostty, .vscode, .neovim]

    private let store: ThemeSwitcherStore

    public init(store: ThemeSwitcherStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 8) {
            headerBar
            presetGrid
        }
        .padding(.horizontal, 12)
        .padding(.top, 2)
        .padding(.bottom, 12)
    }

    private var headerBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                ForEach(Self.appTargets) { target in
                    targetToggleChip(
                        for: target,
                        label: target.displayName,
                        help: "\(target.displayName) へのテーマ適用を切り替え"
                    )
                }
            }

            Spacer(minLength: 6)

            targetToggleChip(
                for: .macOSAppearance,
                label: "OS外観追従",
                leadingIconName: "circle.lefthalf.filled",
                help: "選択テーマのライト / ダークに合わせて macOS の外観モードも切り替える"
            )
        }
        .frame(height: 20)
    }

    private func targetToggleChip(
        for target: ThemeTarget,
        label: String,
        leadingIconName: String? = nil,
        help: String
    ) -> some View {
        let isEnabled = store.enabledTargets.contains(target)
        let accentColor = CaelestiaPalette.primary
        return Button {
            store.toggleTarget(target)
        } label: {
            HStack(spacing: 3.5) {
                if let leadingIconName {
                    Image(systemName: leadingIconName)
                        .font(.system(size: 9, weight: .semibold))
                } else {
                    Image(systemName: isEnabled ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 9, weight: .semibold))
                }
                Text(label)
                    .font(.system(size: 9.5, weight: isEnabled ? .semibold : .medium, design: .rounded))
                if leadingIconName != nil {
                    Image(systemName: isEnabled ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 8.5, weight: .semibold))
                }
            }
            .foregroundStyle(isEnabled ? accentColor : CaelestiaPalette.onSurfaceVariant.opacity(0.65))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                isEnabled
                    ? accentColor.opacity(0.16)
                    : CaelestiaPalette.surfaceContainerHigh.opacity(0.75),
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(isEnabled ? accentColor.opacity(0.55) : .clear, lineWidth: 0.6)
            )
            .contentShape(Capsule())
            .animation(.easeOut(duration: 0.15), value: isEnabled)
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private var presetGrid: some View {
        Grid(alignment: .leading, horizontalSpacing: 7, verticalSpacing: 4) {
            GridRow {
                familyHeader(.catppuccin)
                    .gridCellColumns(4)
            }
            GridRow {
                ForEach(ThemePreset.presets(in: .catppuccin)) { preset in
                    presetCard(for: preset)
                }
            }

            GridRow {
                familyHeader(.rosePine)
                    .gridCellColumns(3)
                familyHeader(.nord)
            }
            .padding(.top, 3)
            GridRow {
                ForEach(ThemePreset.presets(in: .rosePine)) { preset in
                    presetCard(for: preset)
                }
                ForEach(ThemePreset.presets(in: .nord)) { preset in
                    presetCard(for: preset)
                }
            }

            GridRow {
                familyHeader(.everforest)
                    .gridCellColumns(2)
                familyHeader(.gruvbox)
                    .gridCellColumns(2)
            }
            .padding(.top, 3)
            GridRow {
                ForEach(ThemePreset.presets(in: .everforest)) { preset in
                    presetCard(for: preset)
                }
                ForEach(ThemePreset.presets(in: .gruvbox)) { preset in
                    presetCard(for: preset)
                }
            }
        }
    }

    private func familyHeader(_ family: ThemeFamily) -> some View {
        Text(family.displayName)
            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
            .foregroundStyle(CaelestiaPalette.onSurfaceVariant)
            .padding(.horizontal, 2)
    }

    private func presetCard(for preset: ThemePreset) -> some View {
        ThemePresetCard(
            preset: preset,
            isSelected: store.selectedThemeID == preset.id,
            onSelect: { store.selectTheme(preset) }
        )
    }
}

private struct ThemePresetCard: View {
    let preset: ThemePreset
    let isSelected: Bool
    let onSelect: () -> Void

    private var accentColor: Color {
        preset.previewAccent.color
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
            .animation(.easeOut(duration: 0.18), value: isSelected)
        }
        .buttonStyle(.plain)
        .help("\(preset.displayName) (\(preset.appearance.label)) に切り替え")
    }
}
