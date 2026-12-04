import AppKit
import MinimalNotchCore
import MinimalNotchWidgets
import SwiftUI

@MainActor
final class NotchWindowController {
    private let viewModel = NotchViewModel()
    private var expandedPanel: NotchPanel?
    private var compactPanel: NotchPanel?
    private let onQuit: () -> Void

    init(widgets: [any NotchWidget], onQuit: @escaping () -> Void) {
        self.viewModel.widgets = widgets
        self.onQuit = onQuit
    }

    func updateLayout(_ layout: NotchLayout?) {
        viewModel.layout = layout

        guard let layout else {
            hideAllPanels()
            return
        }

        ensurePanels(for: layout)
        expandedPanel?.setFrame(layout.expandedRect, display: true)
        compactPanel?.setFrame(layout.compactRightRect, display: true)
        applyPanelVisibility(for: viewModel.mode)
    }

    func render(state: NotchState) {
        viewModel.mode = state.mode
        viewModel.compactItems = state.compactItems
        applyPanelVisibility(for: state.mode)
    }

    private func ensurePanels(for layout: NotchLayout) {
        if expandedPanel == nil {
            let panel = NotchPanel(contentRect: layout.expandedRect)
            panel.contentView = FirstMouseHostingView(
                rootView: NotchExpandedContainerView(viewModel: viewModel, onQuit: onQuit)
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
        expandedPanel?.orderOut(nil)
        compactPanel?.orderOut(nil)
    }
}
