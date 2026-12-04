import SwiftUI

public struct PomodoroView: View {
    private let store: PomodoroStore

    public init(store: PomodoroStore) {
        self.store = store
    }

    private var accentColor: Color {
        switch store.state.phase {
        case .focus: Color(red: 1.0, green: 0.45, blue: 0.32)
        case .breakTime: Color(red: 0.30, green: 0.82, blue: 0.68)
        }
    }

    public var body: some View {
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
                    .foregroundStyle(accentColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(accentColor.opacity(0.16), in: Capsule())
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
                        .background(accentColor, in: Circle())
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
                }
                .buttonStyle(.plain)
                .help("リセット")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}
