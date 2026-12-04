import AppKit
import MinimalNotchCore
import MinimalNotchWidgets
import SwiftUI

@MainActor
final class NotchWindowController {
    private let viewModel = NotchViewModel()
    private var expandedPanel: NotchPanel?
    private var compactPanel: NotchPanel?
    private var panelFrameShrinkTask: Task<Void, Never>?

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

        ensurePanels(for: layout)
        updateExpandedPanelFrame(to: layout.expandedRect)
        compactPanel?.setFrame(layout.compactRightRect, display: true)
        applyPanelVisibility(for: viewModel.mode)
    }

    func render(state: NotchState) {
        viewModel.mode = state.mode
        viewModel.isPinned = state.isPinned
        viewModel.selectedTabID = state.selectedTabID
        viewModel.compactItems = state.compactItems
        applyPanelVisibility(for: state.mode)
    }

    private func ensurePanels(for layout: NotchLayout) {
        if expandedPanel == nil {
            let panel = NotchPanel(contentRect: layout.expandedRect)
            panel.contentView = FirstMouseHostingView(
                rootView: NotchExpandedContainerView(
                    viewModel: viewModel,
                    onSelectTab: onSelectTab,
                    onTogglePin: onTogglePin,
                    onQuit: onQuit
                )
            )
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

    private func updateExpandedPanelFrame(to targetRect: CGRect) {
        guard let expandedPanel else { return }
        panelFrameShrinkTask?.cancel()
        panelFrameShrinkTask = nil

        let currentFrame = expandedPanel.frame
        let isHiddenOrResting = viewModel.mode == .hidden || viewModel.mode == .compact
        let isGrowing = targetRect.width > currentFrame.width || targetRect.height > currentFrame.height

        if isHiddenOrResting || isGrowing || currentFrame == targetRect {
            expandedPanel.setFrame(targetRect, display: true)
            return
        }

        // タブ縮小時はスプリングアニメーション完了までウィンドウ領域を維持して端のクリップを防ぐ
        panelFrameShrinkTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(280))
            } catch {
                return
            }
            guard !Task.isCancelled, let self, let latestRect = self.viewModel.layout?.expandedRect else {
                return
            }
            self.expandedPanel?.setFrame(latestRect, display: true)
        }
    }

    private func applyPanelVisibility(for mode: NotchMode) {
        guard viewModel.layout != nil else { return }

        switch mode {
        case .expanded, .notifying:
            expandedPanel?.ignoresMouseEvents = false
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
        panelFrameShrinkTask?.cancel()
        expandedPanel?.orderOut(nil)
        compactPanel?.orderOut(nil)
    }
}
