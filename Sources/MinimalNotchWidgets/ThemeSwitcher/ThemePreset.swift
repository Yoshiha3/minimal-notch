import Foundation
import SwiftUI

public struct ThemeRGBColor: Sendable, Equatable, Hashable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public init(hex: UInt32) {
        self.red = Double((hex >> 16) & 0xFF) / 255.0
        self.green = Double((hex >> 8) & 0xFF) / 255.0
        self.blue = Double(hex & 0xFF) / 255.0
    }

    public var color: Color {
        Color(red: red, green: green, blue: blue)
    }
}

public enum ThemeFamily: String, CaseIterable, Sendable, Equatable, Identifiable {
    case catppuccin
    case rosePine
    case nord
    case everforest
    case gruvbox

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .catppuccin: "Catppuccin"
        case .rosePine: "Rosé Pine"
        case .nord: "Nord"
        case .everforest: "Everforest"
        case .gruvbox: "Gruvbox"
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
    case macOSAppearance = "macos_appearance"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .ghostty: "Ghostty"
        case .vscode: "VS Code"
        case .neovim: "Neovim"
        case .macOSAppearance: "OS外観"
        }
    }

    public var iconName: String {
        switch self {
        case .ghostty: "terminal"
        case .vscode: "chevron.left.forwardslash.chevron.right"
        case .neovim: "doc.text"
        case .macOSAppearance: "circle.lefthalf.filled"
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
    public let previewAccent: ThemeRGBColor
    public let previewSwatches: [ThemeRGBColor]

    public static let allPresets: [ThemePreset] = [
        .catppuccinMocha,
        .catppuccinMacchiato,
        .catppuccinFrappe,
        .catppuccinLatte,
        .rosePine,
        .rosePineMoon,
        .rosePineDawn,
        .nord,
        .everforestDark,
        .everforestLight,
        .gruvboxDark,
        .gruvboxLight,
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
        previewAccent: ThemeRGBColor(hex: 0x89B4FA),
        previewSwatches: [
            ThemeRGBColor(hex: 0x89B4FA),
            ThemeRGBColor(hex: 0xCBA6F7),
            ThemeRGBColor(hex: 0x94E2D5),
            ThemeRGBColor(hex: 0xF38BA8),
        ]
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
        previewAccent: ThemeRGBColor(hex: 0x8AADF4),
        previewSwatches: [
            ThemeRGBColor(hex: 0x8AADF4),
            ThemeRGBColor(hex: 0xC6A0F6),
            ThemeRGBColor(hex: 0x8BD5CA),
            ThemeRGBColor(hex: 0xED8796),
        ]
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
        previewAccent: ThemeRGBColor(hex: 0x8CAAEE),
        previewSwatches: [
            ThemeRGBColor(hex: 0x8CAAEE),
            ThemeRGBColor(hex: 0xCA9EE6),
            ThemeRGBColor(hex: 0x81C8BE),
            ThemeRGBColor(hex: 0xE78284),
        ]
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
        previewAccent: ThemeRGBColor(hex: 0x1E66F5),
        previewSwatches: [
            ThemeRGBColor(hex: 0x1E66F5),
            ThemeRGBColor(hex: 0x8839EF),
            ThemeRGBColor(hex: 0x179299),
            ThemeRGBColor(hex: 0xD20F39),
        ]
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
        previewAccent: ThemeRGBColor(hex: 0xC4A7E7),
        previewSwatches: [
            ThemeRGBColor(hex: 0xC4A7E7),
            ThemeRGBColor(hex: 0xEBBCBA),
            ThemeRGBColor(hex: 0x9CCFD8),
            ThemeRGBColor(hex: 0xEB6F92),
        ]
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
        previewAccent: ThemeRGBColor(hex: 0xC4A7E7),
        previewSwatches: [
            ThemeRGBColor(hex: 0xC4A7E7),
            ThemeRGBColor(hex: 0xEA9A97),
            ThemeRGBColor(hex: 0x9CCFD8),
            ThemeRGBColor(hex: 0xEB6F92),
        ]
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
        previewAccent: ThemeRGBColor(hex: 0x907AA9),
        previewSwatches: [
            ThemeRGBColor(hex: 0x907AA9),
            ThemeRGBColor(hex: 0xD7827E),
            ThemeRGBColor(hex: 0x56949F),
            ThemeRGBColor(hex: 0xB4637A),
        ]
    )

    // MARK: - Nord

    public static let nord = ThemePreset(
        id: "nord",
        family: .nord,
        displayName: "Nord",
        shortName: "Nord",
        appearance: .dark,
        ghosttyThemeName: "Nord",
        vscodeThemeName: "Nord",
        vscodeExtensionID: "arcticicestudio.nord-visual-studio-code",
        neovimColorscheme: "nord",
        neovimPluginName: "nord",
        previewBase: ThemeRGBColor(hex: 0x2E3440),
        previewText: ThemeRGBColor(hex: 0xECEFF4),
        previewAccent: ThemeRGBColor(hex: 0x88C0D0),
        previewSwatches: [
            ThemeRGBColor(hex: 0x88C0D0),
            ThemeRGBColor(hex: 0x81A1C1),
            ThemeRGBColor(hex: 0xA3BE8C),
            ThemeRGBColor(hex: 0xBF616A),
        ]
    )

    // MARK: - Everforest

    public static let everforestDark = ThemePreset(
        id: "everforest-dark",
        family: .everforest,
        displayName: "Everforest Dark",
        shortName: "Dark",
        appearance: .dark,
        ghosttyThemeName: "Everforest Dark Med",
        vscodeThemeName: "Everforest Dark",
        vscodeExtensionID: "reesew.everforest-theme",
        neovimColorscheme: "everforest",
        neovimPluginName: "everforest",
        previewBase: ThemeRGBColor(hex: 0x2D353B),
        previewText: ThemeRGBColor(hex: 0xD3C6AA),
        previewAccent: ThemeRGBColor(hex: 0xA7C080),
        previewSwatches: [
            ThemeRGBColor(hex: 0xA7C080),
            ThemeRGBColor(hex: 0x83C092),
            ThemeRGBColor(hex: 0x7FBBB3),
            ThemeRGBColor(hex: 0xE67E80),
        ]
    )

    public static let everforestLight = ThemePreset(
        id: "everforest-light",
        family: .everforest,
        displayName: "Everforest Light",
        shortName: "Light",
        appearance: .light,
        ghosttyThemeName: "Everforest Light Med",
        vscodeThemeName: "Everforest Light",
        vscodeExtensionID: "reesew.everforest-theme",
        neovimColorscheme: "everforest",
        neovimPluginName: "everforest",
        previewBase: ThemeRGBColor(hex: 0xFDF6E3),
        previewText: ThemeRGBColor(hex: 0x5C6A72),
        previewAccent: ThemeRGBColor(hex: 0x8DA101),
        previewSwatches: [
            ThemeRGBColor(hex: 0x8DA101),
            ThemeRGBColor(hex: 0x35A77C),
            ThemeRGBColor(hex: 0x3A94C5),
            ThemeRGBColor(hex: 0xF85552),
        ]
    )

    // MARK: - Gruvbox

    public static let gruvboxDark = ThemePreset(
        id: "gruvbox-dark",
        family: .gruvbox,
        displayName: "Gruvbox Dark",
        shortName: "Dark",
        appearance: .dark,
        ghosttyThemeName: "Gruvbox Dark",
        vscodeThemeName: "Gruvbox Dark Medium",
        vscodeExtensionID: "jdinhlife.gruvbox",
        neovimColorscheme: "gruvbox",
        neovimPluginName: "gruvbox",
        previewBase: ThemeRGBColor(hex: 0x282828),
        previewText: ThemeRGBColor(hex: 0xEBDBB2),
        previewAccent: ThemeRGBColor(hex: 0xFABD2F),
        previewSwatches: [
            ThemeRGBColor(hex: 0xFABD2F),
            ThemeRGBColor(hex: 0xB8BB26),
            ThemeRGBColor(hex: 0x83A598),
            ThemeRGBColor(hex: 0xFB4934),
        ]
    )

    public static let gruvboxLight = ThemePreset(
        id: "gruvbox-light",
        family: .gruvbox,
        displayName: "Gruvbox Light",
        shortName: "Light",
        appearance: .light,
        ghosttyThemeName: "Gruvbox Light",
        vscodeThemeName: "Gruvbox Light Medium",
        vscodeExtensionID: "jdinhlife.gruvbox",
        neovimColorscheme: "gruvbox",
        neovimPluginName: "gruvbox",
        previewBase: ThemeRGBColor(hex: 0xFBF1C7),
        previewText: ThemeRGBColor(hex: 0x3C3836),
        previewAccent: ThemeRGBColor(hex: 0xB57614),
        previewSwatches: [
            ThemeRGBColor(hex: 0xB57614),
            ThemeRGBColor(hex: 0x79740E),
            ThemeRGBColor(hex: 0x427B58),
            ThemeRGBColor(hex: 0x9D0006),
        ]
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
