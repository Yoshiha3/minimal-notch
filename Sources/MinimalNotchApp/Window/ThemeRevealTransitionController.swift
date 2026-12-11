import AppKit
import CoreGraphics
import MinimalNotchCore
import MinimalNotchWidgets
import QuartzCore
import ScreenCaptureKit

/// テーマ切替の画面キャプチャ・円形リビール演出を司る AppKit 実装。
@MainActor
final class ThemeRevealTransitionController: ThemeTransitionPerforming {
    private var hasRequestedScreenCapturePermission = false
    private var activeSession: CircularRevealSession?

    func prepareTransition() async -> (any ThemeTransitionSession)? {
        // 連打時などに前回オーバーレイが写り込まないよう、キャプチャ前に必ず破棄する
        activeSession?.cancelImmediately()
        activeSession = nil

        guard ensureScreenCaptureAccess() else {
            return nil
        }

        let screens = NSScreen.screens
        guard !screens.isEmpty else { return nil }

        let screenSnapshots: [ScreenSnapshotRequest] = screens.compactMap { screen in
            guard let displayID = screen.displayID else { return nil }
            let scale = screen.backingScaleFactor
            return ScreenSnapshotRequest(
                displayID: displayID,
                frame: screen.frame,
                scale: scale,
                pixelWidth: max(1, Int((screen.frame.width * scale).rounded())),
                pixelHeight: max(1, Int((screen.frame.height * scale).rounded()))
            )
        }
        guard !screenSnapshots.isEmpty else { return nil }

        let currentPID = ProcessInfo.processInfo.processIdentifier
        let capturedImages = await Self.captureDisplays(
            requests: screenSnapshots,
            excludingProcessID: currentPID
        )
        guard !Task.isCancelled, !capturedImages.isEmpty else {
            return nil
        }

        // キャプチャ完了までの間に別セッションが立ち上がっていないか念のため再清掃
        activeSession?.cancelImmediately()
        activeSession = nil

        let globalOrigin = resolveRevealOrigin(screens: screens)
        let frames = capturedImages.map(\.frame)
        let maxRadius = ThemeRevealGeometry.maxRadius(from: globalOrigin, covering: frames)
        let duration = ThemeRevealGeometry.revealDuration(forMaxRadius: maxRadius)

        var overlays: [RevealOverlayEntry] = []
        overlays.reserveCapacity(capturedImages.count)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for capture in capturedImages {
            let panel = ThemeRevealOverlayPanel(
                contentRect: capture.frame,
                image: capture.image,
                scale: capture.scale
            )
            panel.orderFrontRegardless()
            let localOrigin = ThemeRevealGeometry.localOrigin(
                globalOrigin: globalOrigin,
                in: capture.frame
            )
            overlays.append(RevealOverlayEntry(panel: panel, localOrigin: localOrigin))
        }
        CATransaction.commit()
        CATransaction.flush()

        let session = CircularRevealSession(
            overlays: overlays,
            maxRadius: maxRadius,
            duration: duration,
            onFinish: { [weak self] finished in
                if self?.activeSession === finished {
                    self?.activeSession = nil
                }
            }
        )
        activeSession = session
        return session
    }

    private func ensureScreenCaptureAccess() -> Bool {
        if CGPreflightScreenCaptureAccess() {
            return true
        }
        if !hasRequestedScreenCapturePermission {
            hasRequestedScreenCapturePermission = true
            _ = CGRequestScreenCaptureAccess()
        }
        return false
    }

    private func resolveRevealOrigin(screens: [NSScreen]) -> CGPoint {
        if let layout = ScreenDetector.detectNotchLayout() {
            return ThemeRevealGeometry.notchOrigin(in: layout.notchRect)
        }
        let fallbackFrame = (NSScreen.main ?? screens[0]).frame
        return CGPoint(x: fallbackFrame.midX, y: fallbackFrame.maxY)
    }

    private static func captureDisplays(
        requests: [ScreenSnapshotRequest],
        excludingProcessID: pid_t
    ) async -> [CapturedScreen] {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(
                false,
                onScreenWindowsOnly: true
            )
            let displaysByID = Dictionary(
                uniqueKeysWithValues: content.displays.map { ($0.displayID, $0) }
            )
            // ノッチパネル自身を除外して純粋なデスクトップ画面のみを静止画化する
            let excludedWindows = content.windows.filter {
                $0.owningApplication?.processID == excludingProcessID
            }

            var results: [CapturedScreen] = []
            results.reserveCapacity(requests.count)

            for request in requests {
                guard !Task.isCancelled else { return [] }
                guard let display = displaysByID[request.displayID] else { continue }

                let filter = SCContentFilter(
                    display: display,
                    excludingWindows: excludedWindows
                )
                guard let image = try await captureSingleDisplayImage(
                    filter: filter,
                    request: request
                ) else {
                    continue
                }
                results.append(
                    CapturedScreen(
                        frame: request.frame,
                        scale: request.scale,
                        image: image
                    )
                )
            }
            return results
        } catch {
            return []
        }
    }

    private static func captureSingleDisplayImage(
        filter: SCContentFilter,
        request: ScreenSnapshotRequest
    ) async throws -> CGImage? {
        if #available(macOS 26.0, *) {
            let configuration = SCScreenshotConfiguration()
            configuration.width = request.pixelWidth
            configuration.height = request.pixelHeight
            configuration.showsCursor = false
            configuration.ignoreShadows = false
            configuration.ignoreClipping = false
            configuration.includeChildWindows = true
            configuration.displayIntent = .local
            configuration.dynamicRange = .sdr

            let output = try await SCScreenshotManager.captureScreenshot(
                contentFilter: filter,
                configuration: configuration
            )
            return output.sdrImage
        } else {
            let configuration = SCStreamConfiguration()
            configuration.width = request.pixelWidth
            configuration.height = request.pixelHeight
            configuration.showsCursor = false
            configuration.capturesAudio = false
            configuration.ignoreShadowsDisplay = false
            configuration.ignoreGlobalClipDisplay = false
            if #available(macOS 14.2, *) {
                configuration.includeChildWindows = true
            }

            return try await SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: configuration
            )
        }
    }
}

private struct ScreenSnapshotRequest: Sendable {
    let displayID: CGDirectDisplayID
    let frame: CGRect
    let scale: CGFloat
    let pixelWidth: Int
    let pixelHeight: Int
}

private struct CapturedScreen {
    let frame: CGRect
    let scale: CGFloat
    let image: CGImage
}

@MainActor
private struct RevealOverlayEntry {
    let panel: ThemeRevealOverlayPanel
    let localOrigin: CGPoint
}

@MainActor
private final class CircularRevealSession: ThemeTransitionSession {
    private var overlays: [RevealOverlayEntry]
    private let maxRadius: CGFloat
    private let duration: TimeInterval
    private let onFinish: (CircularRevealSession) -> Void
    private var isFinished = false
    private var completionContinuation: CheckedContinuation<Void, Never>?

    init(
        overlays: [RevealOverlayEntry],
        maxRadius: CGFloat,
        duration: TimeInterval,
        onFinish: @escaping (CircularRevealSession) -> Void
    ) {
        self.overlays = overlays
        self.maxRadius = maxRadius
        self.duration = duration
        self.onFinish = onFinish
    }

    func revealAndFinish() async {
        guard !isFinished, !overlays.isEmpty else {
            cleanup()
            return
        }

        await withCheckedContinuation { continuation in
            guard !isFinished else {
                continuation.resume()
                return
            }
            self.completionContinuation = continuation

            let startRadius: CGFloat = 0.5
            let endRadius = max(startRadius + 1, maxRadius + 4)
            let timingFunction = CAMediaTimingFunction(controlPoints: 0.32, 0.0, 0.2, 1.0)

            CATransaction.begin()
            CATransaction.setCompletionBlock { [weak self] in
                self?.cleanup()
            }

            for entry in overlays {
                let bounds = entry.panel.overlayBounds
                let startPath = Self.makeCutoutPath(
                    bounds: bounds,
                    origin: entry.localOrigin,
                    radius: startRadius
                )
                let endPath = Self.makeCutoutPath(
                    bounds: bounds,
                    origin: entry.localOrigin,
                    radius: endRadius
                )

                let maskLayer = CAShapeLayer()
                maskLayer.frame = bounds
                maskLayer.fillRule = .evenOdd
                maskLayer.path = endPath
                entry.panel.imageLayer.mask = maskLayer

                let animation = CABasicAnimation(keyPath: "path")
                animation.fromValue = startPath
                animation.toValue = endPath
                animation.duration = duration
                animation.timingFunction = timingFunction
                animation.isRemovedOnCompletion = true
                maskLayer.add(animation, forKey: "circularReveal")
            }

            CATransaction.commit()
        }
    }

    func cancel() async {
        cancelImmediately()
    }

    func cancelImmediately() {
        cleanup()
    }

    private func cleanup() {
        guard !isFinished else { return }
        isFinished = true

        for entry in overlays {
            entry.panel.imageLayer.mask?.removeAllAnimations()
            entry.panel.orderOut(nil)
        }
        overlays.removeAll()

        let continuation = completionContinuation
        completionContinuation = nil
        onFinish(self)
        continuation?.resume()
    }

    private static func makeCutoutPath(bounds: CGRect, origin: CGPoint, radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.addRect(bounds)
        let circleRect = CGRect(
            x: origin.x - radius,
            y: origin.y - radius,
            width: radius * 2,
            height: radius * 2
        )
        path.addEllipse(in: circleRect)
        return path
    }
}

private final class ThemeRevealOverlayPanel: NSPanel {
    let imageLayer = CALayer()

    var overlayBounds: CGRect {
        contentView?.bounds ?? CGRect(origin: .zero, size: frame.size)
    }

    init(contentRect: NSRect, image: CGImage, scale: CGFloat) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        // メニューバーおよびフルスクリーンアプリを覆いつつ、NotchPanel (+3) より1段下に配置する
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 2)
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle,
        ]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        animationBehavior = .none

        let hostView = NSView(frame: NSRect(origin: .zero, size: contentRect.size))
        hostView.wantsLayer = true
        hostView.layer?.backgroundColor = NSColor.clear.cgColor

        imageLayer.frame = hostView.bounds
        imageLayer.contents = image
        imageLayer.contentsScale = scale
        imageLayer.contentsGravity = .resize
        hostView.layer?.addSublayer(imageLayer)

        contentView = hostView
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private extension NSScreen {
    var displayID: CGDirectDisplayID? {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        return CGDirectDisplayID(number.uint32Value)
    }
}
