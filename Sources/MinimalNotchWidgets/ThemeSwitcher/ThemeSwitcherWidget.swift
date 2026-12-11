import MinimalNotchCore
import SwiftUI

@MainActor
public final class ThemeSwitcherWidget: NotchWidget {
    public let id: String = "theme-switcher"
    public let title: String = "テーマ"
    public let store: ThemeSwitcherStore

    public var compactItem: NotchCompactItem? { nil }
    public var onCompactItemChanged: ((NotchCompactItem?) -> Void)?
    public var onNotification: ((NotchNotification) -> Void)?

    public init(
        preferences: ThemeSwitcherPreferences = .default,
        applier: any ThemeTargetApplying = MacOSThemeTargetApplier(),
        appearanceStore: NotchAppearanceStore = .shared,
        onPreferencesChanged: ((ThemeSwitcherPreferences) -> Void)? = nil
    ) {
        self.store = ThemeSwitcherStore(
            preferences: preferences,
            applier: applier,
            appearanceStore: appearanceStore,
            onPreferencesChanged: onPreferencesChanged
        )
    }

    public func makeExpandedView() -> AnyView {
        AnyView(ThemeSwitcherView(store: store))
    }
}
