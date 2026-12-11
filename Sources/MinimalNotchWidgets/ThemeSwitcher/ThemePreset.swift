import Foundation

public enum ThemeFamily: String, CaseIterable, Sendable, Equatable, Identifiable {
    case catppuccin
    case rosePine

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .catppuccin: "Catppuccin"
        case .rosePine: "Rosé Pine"
        }
    }
}

public enum ThemeAppearance: String, Sendable, Equatable {
    case dark
    case light

    public var iconName: String {
        switch self {
        case .dark: "moon.fill"
        case .light: "sun.max.fill"
        }
    }

    public var label: String {
        switch self {
        case .dark: "Dark"
        case .light: "Light"
        }
    }
}

public enum ThemeTarget: String, CaseIterable, Sendable, Equatable, Hashable, Identifiable {
    case ghostty
    case vscode
    case neovim

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .ghostty: "Ghostty"
        case .vscode: "VS Code"
        case .neovim: "Neovim"
        }
    }

    public var iconName: String {
        switch self {
        case .ghostty: "terminal"
        case .vscode: "chevron.left.forwardslash.chevron.right"
        case .neovim: "doc.text"
        }
    }
}

public struct ThemePreset: Sendable, Equatable, Identifiable {
    public let id: String
    public let family: ThemeFamily
    public let displayName: String
    public let shortName: String
    public let appearance: ThemeAppearance
    public let ghosttyThemeName: String
    public let vscodeThemeName: String
    public let vscodeExtensionID: String
    public let neovimColorscheme: String
    public let neovimPluginName: String
    public let previewBase: ThemeRGBColor
    public let previewText: ThemeRGBColor
    public let previewSwatches: [ThemeRGBColor]
    public let notchPalette: NotchThemePalette

    public static let allPresets: [ThemePreset] = [
        .catppuccinMocha,
        .catppuccinMacchiato,
        .catppuccinFrappe,
        .catppuccinLatte,
        .rosePine,
        .rosePineMoon,
        .rosePineDawn,
    ]

    public static func preset(id: String) -> ThemePreset? {
        allPresets.first { $0.id == id }
    }

    public static func presets(in family: ThemeFamily) -> [ThemePreset] {
        allPresets.filter { $0.family == family }
    }

    // MARK: - Catppuccin

    public static let catppuccinMocha = ThemePreset(
        id: "catppuccin-mocha",
        family: .catppuccin,
        displayName: "Catppuccin Mocha",
        shortName: "Mocha",
        appearance: .dark,
        ghosttyThemeName: "Catppuccin Mocha",
        vscodeThemeName: "Catppuccin Mocha",
        vscodeExtensionID: "catppuccin.catppuccin-vsc",
        neovimColorscheme: "catppuccin-mocha",
        neovimPluginName: "catppuccin",
        previewBase: ThemeRGBColor(hex: 0x1E1E2E),
        previewText: ThemeRGBColor(hex: 0xCDD6F4),
        previewSwatches: [
            ThemeRGBColor(hex: 0x89B4FA),
            ThemeRGBColor(hex: 0xCBA6F7),
            ThemeRGBColor(hex: 0x94E2D5),
            ThemeRGBColor(hex: 0xF38BA8),
        ],
        notchPalette: NotchThemePalette(
            surfaceContainer: ThemeRGBColor(hex: 0x1E1E2E),
            surfaceContainerHigh: ThemeRGBColor(hex: 0x313244),
            onSurface: ThemeRGBColor(hex: 0xCDD6F4),
            onSurfaceVariant: ThemeRGBColor(hex: 0xA6ADC8),
            primary: ThemeRGBColor(hex: 0x89B4FA),
            secondary: ThemeRGBColor(hex: 0xCBA6F7),
            tertiary: ThemeRGBColor(hex: 0x94E2D5),
            battery: ThemeRGBColor(hex: 0xA6E3A1),
            warning: ThemeRGBColor(hex: 0xF9E2AF),
            error: ThemeRGBColor(hex: 0xF38BA8),
            pomodoroFocus: ThemeRGBColor(hex: 0xFAB387),
            pomodoroBreak: ThemeRGBColor(hex: 0x94E2D5),
            onNotch: ThemeRGBColor(hex: 0xCDD6F4),
            onNotchVariant: ThemeRGBColor(hex: 0xA6ADC8),
            notchControlSurface: ThemeRGBColor(hex: 0x313244),
            isLightCardSurface: false
        )
    )

    public static let catppuccinMacchiato = ThemePreset(
        id: "catppuccin-macchiato",
        family: .catppuccin,
        displayName: "Catppuccin Macchiato",
        shortName: "Macchiato",
        appearance: .dark,
        ghosttyThemeName: "Catppuccin Macchiato",
        vscodeThemeName: "Catppuccin Macchiato",
        vscodeExtensionID: "catppuccin.catppuccin-vsc",
        neovimColorscheme: "catppuccin-macchiato",
        neovimPluginName: "catppuccin",
        previewBase: ThemeRGBColor(hex: 0x24273A),
        previewText: ThemeRGBColor(hex: 0xCAD3F5),
        previewSwatches: [
            ThemeRGBColor(hex: 0x8AADF4),
            ThemeRGBColor(hex: 0xC6A0F6),
            ThemeRGBColor(hex: 0x8BD5CA),
            ThemeRGBColor(hex: 0xED8796),
        ],
        notchPalette: NotchThemePalette(
            surfaceContainer: ThemeRGBColor(hex: 0x24273A),
            surfaceContainerHigh: ThemeRGBColor(hex: 0x363A4F),
            onSurface: ThemeRGBColor(hex: 0xCAD3F5),
            onSurfaceVariant: ThemeRGBColor(hex: 0xA5ADCB),
            primary: ThemeRGBColor(hex: 0x8AADF4),
            secondary: ThemeRGBColor(hex: 0xC6A0F6),
            tertiary: ThemeRGBColor(hex: 0x8BD5CA),
            battery: ThemeRGBColor(hex: 0xA6DA95),
            warning: ThemeRGBColor(hex: 0xEED49F),
            error: ThemeRGBColor(hex: 0xED8796),
            pomodoroFocus: ThemeRGBColor(hex: 0xF5A97F),
            pomodoroBreak: ThemeRGBColor(hex: 0x8BD5CA),
            onNotch: ThemeRGBColor(hex: 0xCAD3F5),
            onNotchVariant: ThemeRGBColor(hex: 0xA5ADCB),
            notchControlSurface: ThemeRGBColor(hex: 0x363A4F),
            isLightCardSurface: false
        )
    )

    public static let catppuccinFrappe = ThemePreset(
        id: "catppuccin-frappe",
        family: .catppuccin,
        displayName: "Catppuccin Frappé",
        shortName: "Frappé",
        appearance: .dark,
        ghosttyThemeName: "Catppuccin Frappe",
        vscodeThemeName: "Catppuccin Frappé",
        vscodeExtensionID: "catppuccin.catppuccin-vsc",
        neovimColorscheme: "catppuccin-frappe",
        neovimPluginName: "catppuccin",
        previewBase: ThemeRGBColor(hex: 0x303446),
        previewText: ThemeRGBColor(hex: 0xC6D0F5),
        previewSwatches: [
            ThemeRGBColor(hex: 0x8CAAEE),
            ThemeRGBColor(hex: 0xCA9EE6),
            ThemeRGBColor(hex: 0x81C8BE),
            ThemeRGBColor(hex: 0xE78284),
        ],
        notchPalette: NotchThemePalette(
            surfaceContainer: ThemeRGBColor(hex: 0x303446),
            surfaceContainerHigh: ThemeRGBColor(hex: 0x414559),
            onSurface: ThemeRGBColor(hex: 0xC6D0F5),
            onSurfaceVariant: ThemeRGBColor(hex: 0xA5ADCE),
            primary: ThemeRGBColor(hex: 0x8CAAEE),
            secondary: ThemeRGBColor(hex: 0xCA9EE6),
            tertiary: ThemeRGBColor(hex: 0x81C8BE),
            battery: ThemeRGBColor(hex: 0xA6D189),
            warning: ThemeRGBColor(hex: 0xE5C890),
            error: ThemeRGBColor(hex: 0xE78284),
            pomodoroFocus: ThemeRGBColor(hex: 0xEF9F76),
            pomodoroBreak: ThemeRGBColor(hex: 0x81C8BE),
            onNotch: ThemeRGBColor(hex: 0xC6D0F5),
            onNotchVariant: ThemeRGBColor(hex: 0xA5ADCE),
            notchControlSurface: ThemeRGBColor(hex: 0x414559),
            isLightCardSurface: false
        )
    )

    public static let catppuccinLatte = ThemePreset(
        id: "catppuccin-latte",
        family: .catppuccin,
        displayName: "Catppuccin Latte",
        shortName: "Latte",
        appearance: .light,
        ghosttyThemeName: "Catppuccin Latte",
        vscodeThemeName: "Catppuccin Latte",
        vscodeExtensionID: "catppuccin.catppuccin-vsc",
        neovimColorscheme: "catppuccin-latte",
        neovimPluginName: "catppuccin",
        previewBase: ThemeRGBColor(hex: 0xEFF1F5),
        previewText: ThemeRGBColor(hex: 0x4C4F69),
        previewSwatches: [
            ThemeRGBColor(hex: 0x1E66F5),
            ThemeRGBColor(hex: 0x8839EF),
            ThemeRGBColor(hex: 0x179299),
            ThemeRGBColor(hex: 0xD20F39),
        ],
        notchPalette: NotchThemePalette(
            surfaceContainer: ThemeRGBColor(hex: 0xEFF1F5),
            surfaceContainerHigh: ThemeRGBColor(hex: 0xDCE0E8),
            onSurface: ThemeRGBColor(hex: 0x4C4F69),
            onSurfaceVariant: ThemeRGBColor(hex: 0x6C6F85),
            primary: ThemeRGBColor(hex: 0x1E66F5),
            secondary: ThemeRGBColor(hex: 0x8839EF),
            tertiary: ThemeRGBColor(hex: 0x179299),
            battery: ThemeRGBColor(hex: 0x40A02B),
            warning: ThemeRGBColor(hex: 0xDF8E1D),
            error: ThemeRGBColor(hex: 0xD20F39),
            // ポモドーロは黒ノッチ背景へ直接描画するため視認性の高い明度を使う
            pomodoroFocus: ThemeRGBColor(hex: 0xFE640B),
            pomodoroBreak: ThemeRGBColor(hex: 0x209FB5),
            onNotch: ThemeRGBColor(hex: 0xEFF1F5),
            onNotchVariant: ThemeRGBColor(hex: 0xBCC0CC),
            notchControlSurface: ThemeRGBColor(hex: 0x2A2D3A),
            isLightCardSurface: true
        )
    )

    // MARK: - Rosé Pine

    public static let rosePine = ThemePreset(
        id: "rose-pine",
        family: .rosePine,
        displayName: "Rosé Pine",
        shortName: "Main",
        appearance: .dark,
        ghosttyThemeName: "Rose Pine",
        vscodeThemeName: "Rosé Pine",
        vscodeExtensionID: "mvllow.rose-pine",
        neovimColorscheme: "rose-pine-main",
        neovimPluginName: "rose-pine",
        previewBase: ThemeRGBColor(hex: 0x191724),
        previewText: ThemeRGBColor(hex: 0xE0DEF4),
        previewSwatches: [
            ThemeRGBColor(hex: 0xC4A7E7),
            ThemeRGBColor(hex: 0xEBBCBA),
            ThemeRGBColor(hex: 0x9CCFD8),
            ThemeRGBColor(hex: 0xEB6F92),
        ],
        notchPalette: NotchThemePalette(
            surfaceContainer: ThemeRGBColor(hex: 0x1F1D2E),
            surfaceContainerHigh: ThemeRGBColor(hex: 0x26233A),
            onSurface: ThemeRGBColor(hex: 0xE0DEF4),
            onSurfaceVariant: ThemeRGBColor(hex: 0x908CAA),
            primary: ThemeRGBColor(hex: 0xC4A7E7),
            secondary: ThemeRGBColor(hex: 0xEBBCBA),
            tertiary: ThemeRGBColor(hex: 0x9CCFD8),
            battery: ThemeRGBColor(hex: 0x6EB4C2),
            warning: ThemeRGBColor(hex: 0xF6C177),
            error: ThemeRGBColor(hex: 0xEB6F92),
            pomodoroFocus: ThemeRGBColor(hex: 0xEB6F92),
            pomodoroBreak: ThemeRGBColor(hex: 0x9CCFD8),
            onNotch: ThemeRGBColor(hex: 0xE0DEF4),
            onNotchVariant: ThemeRGBColor(hex: 0x908CAA),
            notchControlSurface: ThemeRGBColor(hex: 0x26233A),
            isLightCardSurface: false
        )
    )

    public static let rosePineMoon = ThemePreset(
        id: "rose-pine-moon",
        family: .rosePine,
        displayName: "Rosé Pine Moon",
        shortName: "Moon",
        appearance: .dark,
        ghosttyThemeName: "Rose Pine Moon",
        vscodeThemeName: "Rosé Pine Moon",
        vscodeExtensionID: "mvllow.rose-pine",
        neovimColorscheme: "rose-pine-moon",
        neovimPluginName: "rose-pine",
        previewBase: ThemeRGBColor(hex: 0x232136),
        previewText: ThemeRGBColor(hex: 0xE0DEF4),
        previewSwatches: [
            ThemeRGBColor(hex: 0xC4A7E7),
            ThemeRGBColor(hex: 0xEA9A97),
            ThemeRGBColor(hex: 0x9CCFD8),
            ThemeRGBColor(hex: 0xEB6F92),
        ],
        notchPalette: NotchThemePalette(
            surfaceContainer: ThemeRGBColor(hex: 0x2A273F),
            surfaceContainerHigh: ThemeRGBColor(hex: 0x393552),
            onSurface: ThemeRGBColor(hex: 0xE0DEF4),
            onSurfaceVariant: ThemeRGBColor(hex: 0x908CAA),
            primary: ThemeRGBColor(hex: 0xC4A7E7),
            secondary: ThemeRGBColor(hex: 0xEA9A97),
            tertiary: ThemeRGBColor(hex: 0x9CCFD8),
            battery: ThemeRGBColor(hex: 0x67B0C4),
            warning: ThemeRGBColor(hex: 0xF6C177),
            error: ThemeRGBColor(hex: 0xEB6F92),
            pomodoroFocus: ThemeRGBColor(hex: 0xEA9A97),
            pomodoroBreak: ThemeRGBColor(hex: 0x9CCFD8),
            onNotch: ThemeRGBColor(hex: 0xE0DEF4),
            onNotchVariant: ThemeRGBColor(hex: 0x908CAA),
            notchControlSurface: ThemeRGBColor(hex: 0x393552),
            isLightCardSurface: false
        )
    )

    public static let rosePineDawn = ThemePreset(
        id: "rose-pine-dawn",
        family: .rosePine,
        displayName: "Rosé Pine Dawn",
        shortName: "Dawn",
        appearance: .light,
        ghosttyThemeName: "Rose Pine Dawn",
        vscodeThemeName: "Rosé Pine Dawn",
        vscodeExtensionID: "mvllow.rose-pine",
        neovimColorscheme: "rose-pine-dawn",
        neovimPluginName: "rose-pine",
        previewBase: ThemeRGBColor(hex: 0xFAF4ED),
        previewText: ThemeRGBColor(hex: 0x575279),
        previewSwatches: [
            ThemeRGBColor(hex: 0x907AA9),
            ThemeRGBColor(hex: 0xD7827E),
            ThemeRGBColor(hex: 0x56949F),
            ThemeRGBColor(hex: 0xB4637A),
        ],
        notchPalette: NotchThemePalette(
            surfaceContainer: ThemeRGBColor(hex: 0xFAF4ED),
            surfaceContainerHigh: ThemeRGBColor(hex: 0xF2E9E1),
            onSurface: ThemeRGBColor(hex: 0x575279),
            onSurfaceVariant: ThemeRGBColor(hex: 0x797593),
            primary: ThemeRGBColor(hex: 0x907AA9),
            secondary: ThemeRGBColor(hex: 0xD7827E),
            tertiary: ThemeRGBColor(hex: 0x56949F),
            battery: ThemeRGBColor(hex: 0x286983),
            warning: ThemeRGBColor(hex: 0xEA9D34),
            error: ThemeRGBColor(hex: 0xB4637A),
            pomodoroFocus: ThemeRGBColor(hex: 0xD7827E),
            pomodoroBreak: ThemeRGBColor(hex: 0x56949F),
            onNotch: ThemeRGBColor(hex: 0xFAF4ED),
            onNotchVariant: ThemeRGBColor(hex: 0xCECACD),
            notchControlSurface: ThemeRGBColor(hex: 0x2F2B3E),
            isLightCardSurface: true
        )
    )
}

public enum ThemeTargetOutcome: Sendable, Equatable {
    case applied
    case appliedWithWarning(String)
    case skipped(String)
    case failed(String)
}

public struct ThemeTargetReport: Sendable, Equatable {
    public let target: ThemeTarget
    public let outcome: ThemeTargetOutcome

    public init(target: ThemeTarget, outcome: ThemeTargetOutcome) {
        self.target = target
        self.outcome = outcome
    }
}

public struct ThemeStatusSummary: Sendable, Equatable {
    public enum Level: Sendable, Equatable {
        case success
        case warning
        case error
    }

    public let text: String
    public let level: Level

    public init(text: String, level: Level) {
        self.text = text
        self.level = level
    }
}
