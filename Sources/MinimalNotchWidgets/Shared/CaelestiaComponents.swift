import SwiftUI

enum CaelestiaPalette {
    // High-contrast dark surface hierarchy
    static let surfaceContainer = Color(red: 0.067, green: 0.075, blue: 0.102)
    static let surfaceContainerHigh = Color(red: 0.137, green: 0.149, blue: 0.200)
    static let onSurface = Color(red: 0.969, green: 0.973, blue: 0.988)
    static let onSurfaceVariant = Color(red: 0.680, green: 0.700, blue: 0.785)

    // Vivid accents tuned for high contrast against dark cards
    static let primary = Color(red: 0.302, green: 0.565, blue: 1.000)
    static let secondary = Color(red: 0.776, green: 0.420, blue: 1.000)
    static let tertiary = Color(red: 0.110, green: 0.898, blue: 0.722)
    static let battery = Color(red: 0.231, green: 0.902, blue: 0.459)
    static let warning = Color(red: 1.000, green: 0.690, blue: 0.125)
    static let error = Color(red: 1.000, green: 0.322, blue: 0.322)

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
                    .shadow(color: accent.opacity(0.42), radius: 4)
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
                                    colors: [accent.opacity(0.05), .clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
            }
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(CaelestiaPalette.onSurface.opacity(0.10), lineWidth: 0.75)
            )
    }
}

struct CaelestiaStatusPill: View {
    let text: String
    let accent: Color
    let isHighlighted: Bool
    var fontSize: CGFloat = 9.5
    var verticalPadding: CGFloat = 3

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(isHighlighted ? accent : CaelestiaPalette.onSurfaceVariant)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 6)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity)
            .background(
                isHighlighted
                    ? accent.opacity(0.18)
                    : CaelestiaPalette.surfaceContainerHigh,
                in: Capsule()
            )
    }
}
