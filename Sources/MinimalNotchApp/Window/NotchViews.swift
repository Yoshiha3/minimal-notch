import MinimalNotchCore
import MinimalNotchWidgets
import Observation
import SwiftUI

@MainActor
@Observable
final class NotchViewModel {
    var mode: NotchMode = .hidden
    var compactItems: [NotchCompactItem] = []
    var layout: NotchLayout?
    var widgets: [any NotchWidget] = []
}

struct NotchPanelShape: Shape {
    var topCornerRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else {
            return Path()
        }

        let desiredTop = max(0, topCornerRadius)
        let desiredBottom = max(0, bottomCornerRadius)
        let radiusSum = desiredTop + desiredBottom
        // 開閉アニメーション中に高さ・幅が小さくなっても角丸が破綻しないよう比率を保って縮小する
        let scale: CGFloat = radiusSum > 0
            ? min(1, rect.height / radiusSum, (rect.width / 2) / radiusSum)
            : 1

        let tr = desiredTop * scale
        let br = desiredBottom * scale

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        // 上部はベゼルへ滑らかに繋がる外向きの丸み（逆R）を描く
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - tr, y: rect.minY + tr),
            control: CGPoint(x: rect.maxX - tr, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.maxY - br))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - tr - br, y: rect.maxY),
            control: CGPoint(x: rect.maxX - tr, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX + tr + br, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + tr, y: rect.maxY - br),
            control: CGPoint(x: rect.minX + tr, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX + tr, y: rect.minY + tr))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.minY),
            control: CGPoint(x: rect.minX + tr, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

struct NotchExpandedContainerView: View {
    private static let expandedTopCornerRadius: CGFloat = 14
    private static let collapsedTopCornerRadius: CGFloat = 7
    private static let expandedBottomCornerRadius: CGFloat = 20
    private static let collapsedBottomCornerRadius: CGFloat = 10

    let viewModel: NotchViewModel
    let onQuit: () -> Void

    private var notchHeight: CGFloat {
        viewModel.layout?.notchRect.height ?? 32
    }

    private var notchWidth: CGFloat {
        viewModel.layout?.notchRect.width ?? 200
    }

    private var collapsedWidth: CGFloat {
        // 物理ノッチのベゼル内側に収まる幅から伸縮させる
        max(0, notchWidth - 24)
    }

    private var targetSize: CGSize {
        guard let layout = viewModel.layout else {
            return CGSize(width: collapsedWidth, height: 0)
        }
        switch viewModel.mode {
        case .hidden, .compact:
            return CGSize(width: collapsedWidth, height: 0)
        case .notifying:
            return layout.notificationRect.size
        case .expanded:
            return layout.expandedRect.size
        }
    }

    private var contentSize: CGSize {
        guard let layout = viewModel.layout else {
            return CGSize(width: notchWidth, height: notchHeight)
        }
        switch viewModel.mode {
        case .notifying:
            return layout.notificationRect.size
        case .expanded, .hidden, .compact:
            return layout.expandedRect.size
        }
    }

    private var isVisible: Bool {
        switch viewModel.mode {
        case .expanded, .notifying: true
        case .hidden, .compact: false
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            VStack(spacing: 0) {
                // 物理ノッチと重なる上部余白を確保しつつ、展開時のみ右端に控えめな終了メニューを配置
                HStack {
                    Spacer()
                    if case .expanded = viewModel.mode {
                        Menu {
                            Button("minimal-notch を終了", action: onQuit)
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.55))
                                .frame(width: 24, height: 20)
                                .contentShape(Rectangle())
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .padding(.trailing, 10)
                    }
                }
                .frame(height: notchHeight)

                Group {
                    if case .notifying(let notification) = viewModel.mode {
                        NotchNotificationBannerView(notification: notification)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        HStack(spacing: 12) {
                            ForEach(viewModel.widgets, id: \.id) { widget in
                                widget.makeExpandedView()
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .padding(.horizontal, Self.expandedTopCornerRadius)
            .frame(width: contentSize.width, height: contentSize.height, alignment: .top)
            .frame(width: targetSize.width, height: targetSize.height, alignment: .top)
            .background(Color.black)
            .clipShape(
                NotchPanelShape(
                    topCornerRadius: isVisible ? Self.expandedTopCornerRadius : Self.collapsedTopCornerRadius,
                    bottomCornerRadius: isVisible ? Self.expandedBottomCornerRadius : Self.collapsedBottomCornerRadius
                )
            )
            .contextMenu {
                Button("minimal-notch を終了", action: onQuit)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.spring(response: 0.25, dampingFraction: 0.86), value: viewModel.mode)
    }
}

private struct NotchNotificationBannerView: View {
    let notification: NotchNotification

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: notification.iconName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(.white.opacity(0.14), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(notification.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                if let subtitle = notification.subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

struct CompactRightStatusView: View {
    let viewModel: NotchViewModel

    private var shouldShow: Bool {
        viewModel.mode == .compact && !viewModel.compactItems.isEmpty
    }

    var body: some View {
        HStack(spacing: 10) {
            if shouldShow {
                ForEach(viewModel.compactItems) { item in
                    HStack(spacing: 4) {
                        Image(systemName: item.iconName)
                            .font(.system(size: 11, weight: .semibold))
                        Text(item.text)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .monospacedDigit()
                    }
                    .foregroundStyle(.primary.opacity(item.isDimmed ? 0.55 : 0.92))
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .opacity(shouldShow ? 1 : 0)
        .animation(.easeInOut(duration: 0.18), value: shouldShow)
    }
}
