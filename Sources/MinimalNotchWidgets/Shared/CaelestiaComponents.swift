import Observation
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

public struct NotchThemePalette: Sendable, Equatable {
    public let surfaceContainer: ThemeRGBColor
    public let surfaceContainerHigh: ThemeRGBColor
    public let onSurface: ThemeRGBColor
    public let onSurfaceVariant: ThemeRGBColor
    public let primary: ThemeRGBColor
    public let secondary: ThemeRGBColor
    public let tertiary: ThemeRGBColor
    public let battery: ThemeRGBColor
    public let warning: ThemeRGBColor
    public let error: ThemeRGBColor
    public let pomodoroFocus: ThemeRGBColor
    public let pomodoroBreak: ThemeRGBColor
    public let onNotch: ThemeRGBColor
    public let onNotchVariant: ThemeRGBColor
    public let notchControlSurface: ThemeRGBColor
    public let isLightCardSurface: Bool

    public static let caelestiaDefault = NotchThemePalette(
        surfaceContainer: ThemeRGBColor(red: 0.105, green: 0.100, blue: 0.140),
        surfaceContainerHigh: ThemeRGBColor(red: 0.160, green: 0.152, blue: 0.212),
        onSurface: ThemeRGBColor(red: 0.935, green: 0.922, blue: 0.975),
        onSurfaceVariant: ThemeRGBColor(red: 0.675, green: 0.655, blue: 0.755),
        primary: ThemeRGBColor(red: 0.72, green: 0.77, blue: 1.00),
        secondary: ThemeRGBColor(red: 0.87, green: 0.72, blue: 1.00),
        tertiary: ThemeRGBColor(red: 0.56, green: 0.90, blue: 0.80),
        battery: ThemeRGBColor(red: 0.66, green: 0.91, blue: 0.65),
        warning: ThemeRGBColor(red: 0.98, green: 0.79, blue: 0.45),
        error: ThemeRGBColor(red: 1.00, green: 0.66, blue: 0.63),
        pomodoroFocus: ThemeRGBColor(red: 1.0, green: 0.45, blue: 0.32),
        pomodoroBreak: ThemeRGBColor(red: 0.30, green: 0.82, blue: 0.68),
        onNotch: ThemeRGBColor(red: 0.935, green: 0.922, blue: 0.975),
        onNotchVariant: ThemeRGBColor(red: 0.675, green: 0.655, blue: 0.755),
        notchControlSurface: ThemeRGBColor(red: 0.160, green: 0.152, blue: 0.212),
        isLightCardSurface: false
    )
}

@MainActor
@Observable
public final class NotchAppearanceStore {
    public static let shared = NotchAppearanceStore()

    public var palette: NotchThemePalette

    public init(palette: NotchThemePalette = .caelestiaDefault) {
        self.palette = palette
    }
}

@MainActor
enum CaelestiaPalette {
    static var palette: NotchThemePalette { NotchAppearanceStore.shared.palette }

    static var surfaceContainer: Color { palette.surfaceContainer.color }
    static var surfaceContainerHigh: Color { palette.surfaceContainerHigh.color }
    static var onSurface: Color { palette.onSurface.color }
    static var onSurfaceVariant: Color { palette.onSurfaceVariant.color }

    static var primary: Color { palette.primary.color }
    static var secondary: Color { palette.secondary.color }
    static var tertiary: Color { palette.tertiary.color }
    static var battery: Color { palette.battery.color }
    static var warning: Color { palette.warning.color }
    static var error: Color { palette.error.color }

    static var pomodoroFocus: Color { palette.pomodoroFocus.color }
    static var pomodoroBreak: Color { palette.pomodoroBreak.color }
    static var onNotch: Color { palette.onNotch.color }
    static var onNotchVariant: Color { palette.onNotchVariant.color }
    static var notchControlSurface: Color { palette.notchControlSurface.color }
    static var isLightCardSurface: Bool { palette.isLightCardSurface }

    static func accentColor(severity: MetricSeverity, base: Color) -> Color {
        switch severity {
        case .normal: base
        case .elevated: warning
        case .high: error
        }
    }
}

struct CaelestiaOpenArcGauge: View {
    private static let arcFraction: CGFloat = 250.0 / 360.0
    private static let startAngleDegrees: Double = 145.0

    let valueText: String
    let iconName: String
    let ratio: Double
    let accent: Color
    var diameter: CGFloat = 60.0
    var lineWidth: CGFloat = 6.0
    var valueFontSize: CGFloat = 14.5
    var iconFontSize: CGFloat = 11.0

    private var clampedRatio: CGFloat {
        CGFloat(min(1, max(0, ratio)))
    }

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: Self.arcFraction)
                .stroke(
                    CaelestiaPalette.surfaceContainerHigh,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(Self.startAngleDegrees))

            if clampedRatio > 0.005 {
                Circle()
                    .trim(from: 0, to: Self.arcFraction * clampedRatio)
                    .stroke(
                        accent,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(Self.startAngleDegrees))
                    .shadow(color: accent.opacity(0.28), radius: 3)
                    .animation(.spring(response: 0.45, dampingFraction: 0.82), value: clampedRatio)
            }

            Text(valueText)
                .font(.system(size: valueFontSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(CaelestiaPalette.onSurface)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .offset(y: -2)

            Image(systemName: iconName)
                .font(.system(size: iconFontSize, weight: .semibold))
                .foregroundStyle(accent)
                .offset(y: diameter / 2 - 4)
        }
        .frame(width: diameter, height: diameter)
        .padding(.vertical, 1)
    }
}

struct CaelestiaSurfaceCard<Content: View>: View {
    let accent: Color
    var cornerRadius: CGFloat = 16
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(CaelestiaPalette.surfaceContainer)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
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
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(CaelestiaPalette.onSurface.opacity(0.06), lineWidth: 0.5)
            )
    }
}
