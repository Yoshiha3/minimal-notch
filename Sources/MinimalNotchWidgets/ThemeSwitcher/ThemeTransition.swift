import CoreGraphics
import Foundation

/// ノッチ起点の円形リビールに関する純粋な幾何・タイミング計算。
public enum ThemeRevealGeometry {
    public static let baseRevealDuration: TimeInterval = 0.52
    public static let maxRevealDuration: TimeInterval = 0.68
    public static let referenceMaxRadius: CGFloat = 1300

    /// 物理ノッチ矩形からグローバル座標系上のリビール起点（ノッチ中央）を算出する。
    public static func notchOrigin(in notchRect: CGRect) -> CGPoint {
        CGPoint(x: notchRect.midX, y: notchRect.midY)
    }

    /// グローバル座標系上の起点を、指定ディスプレイのローカル座標系（左下原点）へ変換する。
    public static func localOrigin(globalOrigin: CGPoint, in screenFrame: CGRect) -> CGPoint {
        CGPoint(
            x: globalOrigin.x - screenFrame.minX,
            y: globalOrigin.y - screenFrame.minY
        )
    }

    /// 起点から与えられた全ディスプレイ矩形の四隅までの最大距離（リビール完了半径）を算出する。
    public static func maxRadius(from origin: CGPoint, covering frames: [CGRect]) -> CGFloat {
        var furthest: CGFloat = 0
        for frame in frames {
            let corners = [
                CGPoint(x: frame.minX, y: frame.minY),
                CGPoint(x: frame.maxX, y: frame.minY),
                CGPoint(x: frame.minX, y: frame.maxY),
                CGPoint(x: frame.maxX, y: frame.maxY),
            ]
            for corner in corners {
                let distance = hypot(corner.x - origin.x, corner.y - origin.y)
                if distance > furthest {
                    furthest = distance
                }
            }
        }
        return furthest
    }

    /// 対象アプリ・OS外観の反映速度に応じた描画安定待ち時間を算出する。
    public static func settleDelay(for targets: Set<ThemeTarget>) -> Duration {
        guard !targets.isEmpty else { return .zero }
        if targets.contains(.macOSAppearance) {
            return .milliseconds(320)
        }
        if targets.contains(.vscode) {
            return .milliseconds(260)
        }
        return .milliseconds(120)
    }

    /// リビール最大半径に応じたアニメーション所要時間（秒）を算出する。
    public static func revealDuration(
        forMaxRadius maxRadius: CGFloat,
        referenceRadius: CGFloat = referenceMaxRadius
    ) -> TimeInterval {
        guard maxRadius > referenceRadius, referenceRadius > 0 else {
            return baseRevealDuration
        }
        let extraRatio = Double((maxRadius - referenceRadius) / referenceRadius)
        return min(maxRevealDuration, baseRevealDuration + extraRatio * 0.12)
    }
}

/// 進行中のテーマ切替画面トランジションを制御するセッション境界。
public protocol ThemeTransitionSession: Sendable {
    func revealAndFinish() async
    func cancel() async
}

/// テーマ切替前の画面キャプチャとオーバーレイ表示を行う OS 境界。
public protocol ThemeTransitionPerforming: Sendable {
    func prepareTransition() async -> (any ThemeTransitionSession)?
}

/// 既存の `ThemeTargetApplying` をラップし、画面トランジション演出を差し込むデコレータ。
public final class AnimatedThemeTargetApplier: ThemeTargetApplying {
    public typealias Sleeper = @Sendable (Duration) async throws -> Void

    private let base: any ThemeTargetApplying
    private let transitionPerformer: any ThemeTransitionPerforming
    private let settleDelayProvider: @Sendable (Set<ThemeTarget>) -> Duration
    private let sleep: Sleeper

    public init(
        base: any ThemeTargetApplying,
        transitionPerformer: any ThemeTransitionPerforming,
        settleDelayProvider: @escaping @Sendable (Set<ThemeTarget>) -> Duration = ThemeRevealGeometry.settleDelay(for:),
        sleep: @escaping Sleeper = { try await Task.sleep(for: $0) }
    ) {
        self.base = base
        self.transitionPerformer = transitionPerformer
        self.settleDelayProvider = settleDelayProvider
        self.sleep = sleep
    }

    public func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async {
        guard !targets.isEmpty, !Task.isCancelled else { return }

        let session = await transitionPerformer.prepareTransition()
        if Task.isCancelled {
            await session?.cancel()
            return
        }

        await base.apply(preset: preset, targets: targets)

        guard let session else { return }

        if Task.isCancelled {
            await session.cancel()
            return
        }

        let settleDelay = settleDelayProvider(targets)
        if settleDelay > .zero {
            do {
                try await sleep(settleDelay)
            } catch {
                await session.cancel()
                return
            }
        }

        if Task.isCancelled {
            await session.cancel()
            return
        }

        await withTaskCancellationHandler {
            await session.revealAndFinish()
        } onCancel: {
            Task {
                await session.cancel()
            }
        }
    }
}
