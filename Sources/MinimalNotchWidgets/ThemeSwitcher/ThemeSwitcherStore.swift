import Foundation
import Observation

public struct ThemeSwitcherPreferences: Sendable, Equatable {
    public var selectedThemeID: String?
    public var enabledTargets: Set<ThemeTarget>

    private enum Keys {
        static let selectedThemeID = "minimal_notch.theme_switcher.selected_theme_id"
        static let enabledTargets = "minimal_notch.theme_switcher.enabled_targets"
    }

    public static let `default` = ThemeSwitcherPreferences(
        selectedThemeID: nil,
        enabledTargets: [.ghostty, .vscode, .neovim]
    )

    public init(selectedThemeID: String?, enabledTargets: Set<ThemeTarget>) {
        self.selectedThemeID = selectedThemeID
        self.enabledTargets = enabledTargets
    }

    public static func load(from defaults: UserDefaults = .standard) -> ThemeSwitcherPreferences {
        let selectedThemeID = defaults.string(forKey: Keys.selectedThemeID)
        let enabledTargets: Set<ThemeTarget>
        if let rawList = defaults.stringArray(forKey: Keys.enabledTargets) {
            enabledTargets = Set(rawList.compactMap(ThemeTarget.init(rawValue:)))
        } else {
            enabledTargets = Self.default.enabledTargets
        }
        return ThemeSwitcherPreferences(
            selectedThemeID: selectedThemeID,
            enabledTargets: enabledTargets
        )
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let selectedThemeID {
            defaults.set(selectedThemeID, forKey: Keys.selectedThemeID)
        } else {
            defaults.removeObject(forKey: Keys.selectedThemeID)
        }
        let sortedRaw = enabledTargets.map(\.rawValue).sorted()
        defaults.set(sortedRaw, forKey: Keys.enabledTargets)
    }
}

@MainActor
@Observable
public final class ThemeSwitcherStore {
    public private(set) var selectedThemeID: String?
    public private(set) var enabledTargets: Set<ThemeTarget>

    private let applier: any ThemeTargetApplying
    private let appearanceStore: NotchAppearanceStore
    private let onPreferencesChanged: ((ThemeSwitcherPreferences) -> Void)?
    private var applyTask: Task<Void, Never>?

    public init(
        preferences: ThemeSwitcherPreferences = .default,
        applier: any ThemeTargetApplying = MacOSThemeTargetApplier(),
        appearanceStore: NotchAppearanceStore = .shared,
        onPreferencesChanged: ((ThemeSwitcherPreferences) -> Void)? = nil
    ) {
        self.selectedThemeID = preferences.selectedThemeID
        self.enabledTargets = preferences.enabledTargets
        self.applier = applier
        self.appearanceStore = appearanceStore
        self.onPreferencesChanged = onPreferencesChanged

        if let id = preferences.selectedThemeID, let preset = ThemePreset.preset(id: id) {
            appearanceStore.palette = preset.notchPalette
        }
    }

    @discardableResult
    public func selectTheme(_ preset: ThemePreset) -> Task<Void, Never> {
        selectedThemeID = preset.id
        appearanceStore.palette = preset.notchPalette
        persistPreferences()

        let targets = enabledTargets
        applyTask?.cancel()

        let task = Task { [applier] in
            _ = await applier.apply(preset: preset, targets: targets)
        }
        applyTask = task
        return task
    }

    public func toggleTarget(_ target: ThemeTarget) {
        if enabledTargets.contains(target) {
            enabledTargets.remove(target)
        } else {
            enabledTargets.insert(target)
        }
        persistPreferences()
    }

    private func persistPreferences() {
        onPreferencesChanged?(
            ThemeSwitcherPreferences(
                selectedThemeID: selectedThemeID,
                enabledTargets: enabledTargets
            )
        )
    }
}
