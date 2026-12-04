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
            self?.emitCurrentLocation()
        }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.emitCurrentLocation()
            return event
        }
    }

    private nonisolated func emitCurrentLocation() {
        let location = NSEvent.mouseLocation
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                self.onMouseMoved(location)
            }
        } else {
            Task { @MainActor [weak self] in
                self?.onMouseMoved(location)
            }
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
