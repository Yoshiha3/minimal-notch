import MinimalNotchCore
import MinimalNotchWidgets
import Observation
import SwiftUI

@MainActor
@Observable
final class NotchViewModel {
    var mode: NotchMode = .hidden
    var isPinned: Bool = false
    var compactItems: [NotchCompactItem] = []
    var layout: NotchLayout?
    var tabs: [NotchTab] = []
    var selectedTabID: String?
    var widgetsByID: [String: any NotchWidget] = [:]

    var activeTab: NotchTab? {
        if let selectedTabID, let match = tabs.first(where: { $0.id == selectedTabID }) {
            return match
        }
        return tabs.first
    }

    var activeTabIndex: Int {
        if let selectedTabID, let index = tabs.firstIndex(where: { $0.id == selectedTabID }) {
            return index
        }
        return 0
    }

    func widgets(for tab: NotchTab) -> [any NotchWidget] {
        tab.widgetIDs.compactMap { widgetsByID[$0] }
    }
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
    let onSelectTab: (String) -> Void
    let onTogglePin: () -> Void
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

    private var activeInnerWidth: CGFloat {
        innerWidth(for: contentSize.width)
    }

    private func innerWidth(for expandedWidth: CGFloat) -> CGFloat {
        max(0, max(expandedWidth, notchWidth) - Self.expandedTopCornerRadius * 2)
    }

    private func tabSlideOffset(
        tabIndex: Int,
        activeIndex: Int,
        tabInnerWidth: CGFloat,
        activeInnerWidth: CGFloat
    ) -> CGFloat {
        guard tabIndex != activeIndex else { return 0 }
        let distance = (activeInnerWidth + tabInnerWidth) / 2
        return tabIndex < activeIndex ? -distance : distance
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            VStack(spacing: 0) {
                // 物理ノッチと重なる上部余白を確保しつつ、展開時のみ右端にピン留め・終了メニューを配置
                HStack(spacing: 2) {
                    Spacer()
                    if case .expanded = viewModel.mode {
                        Button(action: onTogglePin) {
                            Image(systemName: viewModel.isPinned ? "pin.fill" : "pin")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(
                                    viewModel.isPinned
                                        ? Color(red: 1.0, green: 0.68, blue: 0.28)
                                        : .white.opacity(0.55)
                                )
                                .frame(width: 22, height: 20)
                                .background(
                                    viewModel.isPinned
                                        ? Color(red: 1.0, green: 0.68, blue: 0.28).opacity(0.18)
                                        : .clear,
                                    in: RoundedRectangle(cornerRadius: 5)
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(viewModel.isPinned ? "ピン留めを解除" : "パネルをピン留め")

                        Menu {
                            Button(viewModel.isPinned ? "ピン留めを解除" : "パネルをピン留め", action: onTogglePin)
                            Divider()
                            Button("minimal-notch を終了", action: onQuit)
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.55))
                                .frame(width: 22, height: 20)
                                .contentShape(Rectangle())
                        }
                        .menuStyle(.button)
                        .buttonStyle(.plain)
                        .menuIndicator(.hidden)
                        .frame(width: 22, height: 20)
                        .fixedSize()
                        .padding(.trailing, 4)
                    }
                }
                .frame(height: notchHeight)

                Group {
                    if case .notifying(let notification) = viewModel.mode {
                        NotchNotificationBannerView(notification: notification)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        VStack(spacing: 0) {
                            if viewModel.tabs.count > 1 {
                                NotchTabBarView(
                                    tabs: viewModel.tabs,
                                    selectedTabID: viewModel.activeTab?.id,
                                    onSelectTab: onSelectTab
                                )
                            }

                            let activeTabIndex = viewModel.activeTabIndex
                            // 非選択タブの固有サイズ（幅・高さ）が他タブへ漏れないようタブ固有サイズに固定し、
                            // 外枠クリップ（NotchPanelShape）との二重マスクを避けるためタブ単位で compositingGroup にまとめる
                            GeometryReader { contentProxy in
                                ZStack(alignment: .top) {
                                    ForEach(Array(viewModel.tabs.enumerated()), id: \.element.id) { index, tab in
                                        let isSelected = index == activeTabIndex
                                        let tabWidth = innerWidth(for: tab.expandedSize.width)
                                        let tabHeight = max(
                                            0,
                                            contentProxy.size.height + (tab.expandedSize.height - contentSize.height)
                                        )

                                        HStack(spacing: 12) {
                                            ForEach(viewModel.widgets(for: tab), id: \.id) { widget in
                                                widget.makeExpandedView()
                                            }
                                        }
                                        .frame(width: tabWidth, height: tabHeight, alignment: .top)
                                        .compositingGroup()
                                        .offset(
                                            x: tabSlideOffset(
                                                tabIndex: index,
                                                activeIndex: activeTabIndex,
                                                tabInnerWidth: tabWidth,
                                                activeInnerWidth: activeInnerWidth
                                            )
                                        )
                                        .opacity(isSelected ? 1 : 0)
                                        .allowsHitTesting(isSelected)
                                        .accessibilityHidden(!isSelected)
                                    }
                                }
                                .frame(width: contentProxy.size.width, height: contentProxy.size.height, alignment: .top)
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
                Button(viewModel.isPinned ? "ピン留めを解除" : "パネルをピン留め", action: onTogglePin)
                Divider()
                Button("minimal-notch を終了", action: onQuit)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
        .animation(.spring(response: 0.25, dampingFraction: 0.86), value: viewModel.mode)
        .animation(.spring(response: 0.25, dampingFraction: 0.86), value: viewModel.selectedTabID)
    }
}

private struct NotchTabBarView: View {
    let tabs: [NotchTab]
    let selectedTabID: String?
    let onSelectTab: (String) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(tabs) { tab in
                let isSelected = tab.id == selectedTabID
                Button {
                    onSelectTab(tab.id)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: tab.iconName)
                            .font(.system(size: 10, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.55))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        isSelected ? .white.opacity(0.16) : .clear,
                        in: Capsule()
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(.white.opacity(0.06), in: Capsule())
        .padding(.top, 2)
        .padding(.bottom, 6)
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
