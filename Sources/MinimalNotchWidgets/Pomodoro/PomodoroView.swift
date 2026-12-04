import SwiftUI

public struct PomodoroView: View {
    private let store: PomodoroStore

    public init(store: PomodoroStore) {
        self.store = store
    }

    private func accentColor(for phase: PomodoroPhase) -> Color {
        switch phase {
        case .focus: Color(red: 1.0, green: 0.45, blue: 0.32)
        case .breakTime: Color(red: 0.30, green: 0.82, blue: 0.68)
        }
    }

    private var currentAccentColor: Color {
        accentColor(for: store.state.phase)
    }

    public var body: some View {
        Group {
            if store.isEditing {
                editBody
            } else {
                timerBody
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .animation(.easeInOut(duration: 0.16), value: store.isEditing)
    }

    private var timerBody: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Button {
                    store.send(.switchPhase)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: store.state.phase.iconName)
                            .font(.system(size: 11, weight: .semibold))
                        Text(store.state.phase.label)
                            .font(.system(size: 12, weight: .medium))
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 9, weight: .medium))
                            .opacity(0.65)
                    }
                    .foregroundStyle(currentAccentColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(currentAccentColor.opacity(0.16), in: Capsule())
                }
                .buttonStyle(.plain)
                .help("集中 / 休憩を切り替え")

                Text(store.formattedTime)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                Button {
                    store.send(.toggleStartPause)
                } label: {
                    Image(systemName: store.state.runState == .running ? "pause.fill" : "play.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: 36, height: 36)
                        .background(currentAccentColor, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(store.state.runState == .running ? "一時停止" : "開始")

                Button {
                    store.send(.reset)
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.12), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("リセット")

                Button {
                    store.isEditing = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.12), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("時間を設定")
            }
        }
    }

    private var editBody: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                durationRow(for: .focus)
                durationRow(for: .breakTime)
            }

            Spacer(minLength: 4)

            Button {
                store.isEditing = false
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 36, height: 36)
                    .background(currentAccentColor, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("完了")
        }
    }

    private func durationRow(for phase: PomodoroPhase) -> some View {
        let config = store.state.config
        let step = PomodoroConfig.stepMinutes(for: phase)
        let minutes = config.durationMinutes(for: phase)
        let canDecrement = config.canAdjust(phase: phase, deltaMinutes: -step)
        let canIncrement = config.canAdjust(phase: phase, deltaMinutes: step)
        let color = accentColor(for: phase)

        return HStack(spacing: 10) {
            HStack(spacing: 5) {
                Image(systemName: phase.iconName)
                    .font(.system(size: 11, weight: .semibold))
                Text(phase.label)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(color)
            .frame(width: 52, alignment: .leading)

            HStack(spacing: 8) {
                stepButton(systemName: "minus", enabled: canDecrement, help: "-\(step)分") {
                    store.send(.adjustDuration(phase: phase, deltaMinutes: -step))
                }

                Text("\(minutes)分")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .frame(minWidth: 42)

                stepButton(systemName: "plus", enabled: canIncrement, help: "+\(step)分") {
                    store.send(.adjustDuration(phase: phase, deltaMinutes: step))
                }
            }
        }
    }

    private func stepButton(
        systemName: String,
        enabled: Bool,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(enabled ? 0.9 : 0.3))
                .frame(width: 26, height: 26)
                .background(.white.opacity(enabled ? 0.14 : 0.06), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .help(help)
    }
}
