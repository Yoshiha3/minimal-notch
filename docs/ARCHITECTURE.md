# minimal-notch アーキテクチャ概要（ARCHITECTURE.md）

コードを細かく追わなくても全体の構成と処理の流れを把握するためのドキュメントです。

## 1. モジュール構成と依存関係

SwiftPM の 3 ターゲット構成とし、依存関係は一方向のみに制限します。

```text
MinimalNotchApp          (AppKitウィンドウ制御・マウス監視・画面検出・DI組み立て)
   ├──▶ MinimalNotchWidgets  (各ウィジェットの純粋ロジック + SwiftUI View)
   │        └──▶ MinimalNotchCore
   └──▶ MinimalNotchCore     (純粋ロジック: ノッチ座標計算・状態遷移・契約プロトコル)
```

| ターゲット | 依存先 | 責務 | テスト対象 |
| --- | --- | --- | --- |
| `MinimalNotchCore` | Foundation のみ（UIフレームワーク非依存） | ノッチ領域計算、開閉・通知状態マシン、通知・コンパクト表示のデータ型定義 | `MinimalNotchCoreTests`（主要対象） |
| `MinimalNotchWidgets` | `MinimalNotchCore`, SwiftUI | 各ウィジェットのドメインロジック（純粋関数／状態型）と SwiftUI View | `MinimalNotchWidgetsTests`（ロジック対象） |
| `MinimalNotchApp` | `MinimalNotchCore`, `MinimalNotchWidgets`, AppKit, SwiftUI | アプリ起動、物理ノッチ画面検出、`NSPanel` 制御、マウス座標監視、効果音再生、ウィジェット登録 | 手動確認（薄いシェルに留める） |

## 2. エントリーポイントからの呼び出しツリー

アプリ起動から描画・イベント処理・終了までの大まかな処理フローです。

```text
MinimalNotchApp (@main)
 └─ AppDelegate.applicationDidFinishLaunching()
     ├─ NSApp.setActivationPolicy(.accessory)           // Dock非表示で常駐
     ├─ NotchCoordinator.start()                        // 全体オーケストレーション
     │   ├─ WidgetRegistry.defaultWidgets()             // 初期ウィジェット登録
     │   │   └─ PomodoroWidget                          // ポモドーロ（ロジック + View）
     │   ├─ ScreenDetector.detectNotchScreen()          // 物理ノッチ搭載画面を検出
     │   │   └─ NotchGeometry.calculate(screenMetrics)  // [Core純粋関数] ノッチ/右側/展開矩形を算出
     │   ├─ NotchWindowController.setupPanels()         // 非アクティブNSPanelを配置（フルスクリーン対応）
     │   │   ├─ ExpandedNotchPanel                      // 展開・通知用黒背景パネル
     │   │   └─ CompactStatusPanel                      // ノッチ右側・背景なしパネル
     │   ├─ MouseTracker.start()                        // マウス位置を監視（グローバル + ローカル）
     │   │   └─ onMouseMoved(point)
     │   │       ├─ NotchGeometry.hitTest(point, state) // [Core純粋関数] ノッチ/パネル内判定
     │   │       ├─ NotchStateMachine.reduce(event)     // [Core純粋関数] hidden/compact/expanded/notifying遷移
     │   │       └─ NotchWindowController.render(state) // 状態に応じてパネル表示・サイズ・アニメーション更新
     │   └─ WidgetEventStream                           // ウィジェットからの状態変化・通知を購読
     │       ├─ onCompactStatusChanged(item?)           // コンパクト表示の有無を状態マシンへ反映
     │       └─ onNotification(notification)
     │           ├─ NotchStateMachine.reduce(.notify)   // notifying状態へ遷移（一定時間後に自動復帰）
     │           └─ SoundPlayer.play(effect)            // 控えめなシステム効果音（NSSound）を再生
     └─ AppQuitAction                                   // 展開ノッチ内メニュー／右クリックから終了
         └─ NSApp.terminate(nil)
```

### ポモドーロウィジェット内部の処理ツリー

```text
PomodoroWidget
 ├─ PomodoroView (SwiftUI)                              // 展開時のタイマー表示・操作ボタン
 │   └─ PomodoroStore (@Observable / 薄い状態保持)
 │       ├─ dispatch(action)                            // start / pause / reset / switchPhase / tick
 │       │   └─ PomodoroEngine.reduce(state, action)    // [純粋関数] 残時間計算・00:00での自動フェーズ移行
 │       ├─ compactItem                                 // [純粋関数] running/paused時のみ右側コンパクトデータ生成
 │       └─ onPhaseCompleted -> NotchNotification       // 00:00到達時にコアへ通知イベントを発行
 └─ TimerDriver (1秒Tickの副作用をプロトコルで分離)
```

## 3. 純粋ロジックと副作用の境界

テスト容易性を高めるため、以下のように責務を明確に分ける。

- **純粋関数・値型（ユニットテスト必須）**:
  - `NotchGeometry`: 画面フレーム・`safeAreaInsets`・左右補助領域から物理ノッチ矩形、右側コンパクト領域、展開パネル矩形、ヒット判定を計算
  - `NotchStateMachine`: `(現在状態, イベント) -> (次状態, 発行エフェクト)` の状態遷移
  - `PomodoroEngine`: `(タイマー状態, アクション/経過秒) -> (次状態, 完了イベント?)` の計算と `MM:SS` フォーマット
- **副作用・OS境界（App層／プロトコル背後へ隔離）**:
  - `NSScreen` からのディスプレイ情報取得・ディスプレイ構成変更通知
  - `NSPanel` の生成・レベル設定・アニメーション
  - `NSEvent` グローバル／ローカルマウス監視
  - 1秒周期のタイマー駆動（`Timer` / `ContinuousClock`）
  - システム効果音再生（`NSSound`）

## 4. ディレクトリ構成（予定）

```text
minimal-notch/
├── GEMINI.md
├── README.md
├── Package.swift
├── docs/
│   ├── SPEC.md
│   └── ARCHITECTURE.md
├── Sources/
│   ├── MinimalNotchCore/
│   │   ├── Geometry/        # ノッチ座標計算・ヒット判定
│   │   ├── State/           # 開閉・通知の状態マシン
│   │   └── Protocol/        # コンパクト表示・通知モデル・ウィジェット契約
│   ├── MinimalNotchWidgets/
│   │   └── Pomodoro/        # ポモドーロ純粋ロジック + SwiftUI View
│   └── MinimalNotchApp/
│       ├── App/             # エントリーポイント・AppDelegate・Coordinator
│       ├── Window/          # NSPanel管理・画面検出・マウス監視
│       └── Audio/           # NSSound再生
└── Tests/
    ├── MinimalNotchCoreTests/
    └── MinimalNotchWidgetsTests/
```

## 5. 将来のタブ拡張ポイント

将来「タブごとに複数ウィジェットを配置する」機能を追加する際は、以下の最小変更で拡張できるよう設計する。

- `MinimalNotchCore` に `NotchTab`（`id`, `title`, `widgetIDs`）と選択中タブ状態を追加。
- `MinimalNotchApp` の展開パネル内ビューに、タブが 2 つ以上ある時だけ表示されるタブバー層を挟む。
- 各ウィジェット（`MinimalNotchWidgets`）はタブの存在を知らず、単体ウィジェットのまま変更不要で動作する。
