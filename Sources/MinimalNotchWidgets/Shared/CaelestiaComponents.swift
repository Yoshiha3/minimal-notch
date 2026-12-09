import SwiftUI

enum CaelestiaPalette {
    // Material Design 3 dark tonal surface hierarchy inspired by Caelestia Shell
    static let surfaceContainer = Color(red: 0.105, green: 0.100, blue: 0.140)
    static let surfaceContainerHigh = Color(red: 0.160, green: 0.152, blue: 0.212)
    static let onSurface = Color(red: 0.935, green: 0.922, blue: 0.975)
    static let onSurfaceVariant = Color(red: 0.675, green: 0.655, blue: 0.755)

    // Material You pastel tonal accents
    static let primary = Color(red: 0.72, green: 0.77, blue: 1.00)
    static let secondary = Color(red: 0.87, green: 0.72, blue: 1.00)
    static let tertiary = Color(red: 0.56, green: 0.90, blue: 0.80)
    static let battery = Color(red: 0.66, green: 0.91, blue: 0.65)
    static let warning = Color(red: 0.98, green: 0.79, blue: 0.45)
    static let error = Color(red: 1.00, green: 0.66, blue: 0.63)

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
