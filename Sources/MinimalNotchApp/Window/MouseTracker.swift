import AppKit

@MainActor
final class MouseTracker {
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private let onMouseMoved: @MainActor (CGPoint) -> Void

    init(onMouseMoved: @escaping @MainActor (CGPoint) -> Void) {
        self.onMouseMoved = onMouseMoved
    }

    func start() {
        stop()

        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            let location = NSEvent.mouseLocation
            Task { @MainActor in
                self?.onMouseMoved(location)
            }
        }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            let location = NSEvent.mouseLocation
            Task { @MainActor in
                self?.onMouseMoved(location)
            }
            return event
        }
    }

    func stop() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
    }
}
