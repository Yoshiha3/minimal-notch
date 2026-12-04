import AppKit
import MinimalNotchCore
import MinimalNotchWidgets
import SwiftUI

@MainActor
final class NotchWindowController {
    private let viewModel = NotchViewModel()
    private var expandedPanel: NotchPanel?
    private var compactPanel: NotchPanel?
    private var acceptsMouseEvents: Bool = false

    private let onSelectTab: (String) -> Void
    private let onTogglePin: () -> Void
    private let onQuit: () -> Void

    init(
        tabs: [NotchTab],
        widgets: [any NotchWidget],
        onSelectTab: @escaping (String) -> Void,
        onTogglePin: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.viewModel.tabs = tabs
        self.viewModel.selectedTabID = tabs.first?.id
        self.viewModel.widgetsByID = Dictionary(uniqueKeysWithValues: widgets.map { ($0.id, $0) })
        self.onSelectTab = onSelectTab
        self.onTogglePin = onTogglePin
        self.onQuit = onQuit
    }

    func updateLayout(_ layout: NotchLayout?) {
        viewModel.layout = layout

        guard let layout else {
            hideAllPanels()
            return
        }

        let panelRect = expandedPanelContainerRect(for: layout)
        ensurePanels(for: layout, expandedPanelRect: panelRect)
        if let expandedPanel, expandedPanel.frame != panelRect {
            expandedPanel.setFrame(panelRect, display: true)
        }
        compactPanel?.setFrame(layout.compactRightRect, display: true)
        applyPanelVisibility(for: viewModel.mode)
    }

    func render(state: NotchState) {
        viewModel.mode = state.mode
        viewModel.isPinned = state.isPinned
        viewModel.selectedTabID = state.selectedTabID
        viewModel.compactItems = state.compactItems
        acceptsMouseEvents = state.acceptsMouseEvents
        applyPanelVisibility(for: state.mode)
    }

    private func expandedPanelContainerRect(for layout: NotchLayout) -> CGRect {
        NotchGeometry.panelContainerRect(
            layout: layout,
            candidateSizes: viewModel.tabs.map(\.expandedSize)
        )
    }

    private func ensurePanels(for layout: NotchLayout, expandedPanelRect: CGRect) {
        if expandedPanel == nil {
            let panel = NotchPanel(contentRect: expandedPanelRect)
            let hostingView = FirstMouseHostingView(
                rootView: NotchExpandedContainerView(
                    viewModel: viewModel,
                    onSelectTab: onSelectTab,
                    onTogglePin: onTogglePin,
                    onQuit: onQuit
                )
            )
            // ウィンドウ枠を最大サイズで固定しているため、表示領域外の透明余白は背後に透過する
            hostingView.shouldAcceptHitAtScreenPoint = { [weak self] screenPoint in
                guard let self, let currentLayout = self.viewModel.layout else {
                    return false
                }
                return NotchGeometry.hitTest(
                    point: screenPoint,
                    layout: currentLayout,
                    mode: self.viewModel.mode
                )
            }
            panel.contentView = hostingView
            panel.ignoresMouseEvents = true
            panel.orderFrontRegardless()
            expandedPanel = panel
        }

        if compactPanel == nil {
            let panel = NotchPanel(contentRect: layout.compactRightRect)
            panel.contentView = NSHostingView(
                rootView: CompactRightStatusView(viewModel: viewModel)
            )
            panel.ignoresMouseEvents = true
            panel.orderFrontRegardless()
            compactPanel = panel
        }
    }

    private func applyPanelVisibility(for mode: NotchMode) {
        guard viewModel.layout != nil else { return }

        switch mode {
        case .expanded, .notifying:
            // WindowServerレベルで透明余白を背後のアプリへ透過させるため、表示領域内ホバー時のみイベントを受け取る
            expandedPanel?.ignoresMouseEvents = !acceptsMouseEvents
            expandedPanel?.orderFrontRegardless()
            compactPanel?.orderOut(nil)

        case .compact:
            expandedPanel?.ignoresMouseEvents = true
            compactPanel?.orderFrontRegardless()

        case .hidden:
            expandedPanel?.ignoresMouseEvents = true
            compactPanel?.orderOut(nil)
        }
    }

    private func hideAllPanels() {
        expandedPanel?.orderOut(nil)
        compactPanel?.orderOut(nil)
    }
}
