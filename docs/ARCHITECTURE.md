# minimal-notch アーキテクチャ概要（ARCHITECTURE.md）

コードを細かく追わなくても全体の構成と処理の流れを把握するためのドキュメントです。

## 1. モジュール構成と依存関係

SwiftPM の 3 ターゲット構成とし、依存関係は一方向のみに制限します。

```text
MinimalNotchApp          (AppKitウィンドウ制御・マウス監視・画面検出・DI組み立て)
   ├──▶ MinimalNotchWidgets  (各ウィジェットの純粋ロジック + SwiftUI View)
   │        └──▶ MinimalNotchCore
   └──▶ MinimalNotchCore     (純粋ロジック: ノッチ座標計算・状態遷移・データモデル)
```

| ターゲット | 依存先 | 責務 | テスト対象 |
| --- | --- | --- | --- |
| `MinimalNotchCore` | Foundation / CoreGraphics（AppKit・SwiftUI非依存） | ノッチ領域計算、開閉・通知状態マシン、コンパクト表示・通知・設定モデル | `MinimalNotchCoreTests`（主要対象） |
| `MinimalNotchWidgets` | `MinimalNotchCore`, SwiftUI, Observation | `NotchWidget` プロトコル、各ウィジェットの純粋ロジックと SwiftUI View | `MinimalNotchWidgetsTests`（ロジック対象） |
| `MinimalNotchApp` | `MinimalNotchCore`, `MinimalNotchWidgets`, AppKit, SwiftUI | アプリ起動、物理ノッチ画面検出、`NSPanel` 制御、マウス座標監視、効果音再生、ウィジェット登録 | 手動確認（薄いシェルに留める） |

## 2. エントリーポイントからの呼び出しツリー

アプリ起動から描画・イベント処理・終了までの大まかな処理フローです。

```text
MinimalNotchEntry (@main)
 └─ AppDelegate.applicationDidFinishLaunching()
     ├─ NSApp.setActivationPolicy(.accessory)                  // Dock非表示で常駐
     ├─ PomodoroWidget()                                       // 初期ウィジェット生成
     └─ NotchCoordinator.start()                               // 全体オーケストレーション
         ├─ bindWidgets()                                      // ウィジェットのコンパクト更新・通知を購読
         ├─ refreshScreenLayout()
         │   ├─ ScreenDetector.detectNotchLayout()             // 物理ノッチ搭載画面を検出
         │   │   └─ NotchGeometry.calculate(screen:config:)    // [Core純粋関数] ノッチ/右側/展開/通知矩形を算出
         │   └─ NotchWindowController.updateLayout()           // 非アクティブNotchPanel配置（フルスクリーン対応）
         │       ├─ expandedPanel (NotchExpandedContainerView) // 展開・通知用黒背景パネル + 終了メニュー
         │       └─ compactPanel (CompactRightStatusView)      // ノッチ右側・背景なしパネル
         ├─ observeScreenChanges()                             // ディスプレイ構成変更時にレイアウト再計算
         ├─ MouseTracker.start()                               // グローバル＋ローカルのマウス位置監視
         │   └─ handleMouseMoved(to:)
         │       ├─ NotchGeometry.hitTest(point:layout:mode:)  // [Core純粋関数] ホバー判定（最上端含む）
         │       └─ dispatch(.hoverChanged(_))
         │           ├─ NotchStateMachine.reduce(state:event:) // [Core純粋関数] 4状態遷移とエフェクト発行
         │           ├─ NotchWindowController.render(state:)   // 状態に応じてパネル表示・マウス透過を更新
         │           └─ handleEffect(_:)                       // 効果音再生・通知自動クローズのスケジュール管理
         │               └─ SystemSoundPlayer.playNotification()
         └─ onQuit -> NSApp.terminate(nil)                     // 展開ノッチ内メニュー／右クリックから終了
```

### ポモドーロウィジェット内部の処理ツリー

```text
PomodoroWidget (NotchWidget)
 ├─ PomodoroView (SwiftUI)                                     // 展開時のタイマー表示・操作ボタン
 └─ PomodoroStore (@Observable / 薄い状態保持＋1秒Tick駆動)
     ├─ send(action)                                           // start / pause / toggleStartPause / reset / switchPhase / tick
     │   ├─ PomodoroEngine.reduce(state:action:)               // [純粋関数] 残時間計算・00:00での自動フェーズ移行
     │   ├─ PomodoroEngine.compactItem(for:)                   // [純粋関数] running/paused時のみ右側コンパクトデータ生成
     │   └─ PomodoroEngine.notification(for:config:)           // [純粋関数] 00:00到達時の通知モデル生成
     └─ onCompactItemChanged / onNotification -> NotchCoordinator
```

## 3. 純粋ロジックと副作用の境界

テスト容易性を高めるため、以下のように責務を明確に分ける。

- **純粋関数・値型（ユニットテスト必須）**:
  - `NotchGeometry`: 画面フレーム・`safeAreaInsets`・左右補助領域から物理ノッチ矩形、右側コンパクト領域、展開・通知パネル矩形、ヒット判定を計算
  - `NotchStateMachine`: `(現在状態, イベント) -> (次状態, 発行エフェクト)` の状態遷移
  - `PomodoroEngine`: `(タイマー状態, アクション/経過秒) -> (次状態, 完了イベント?)` の計算、`MM:SS` フォーマット、コンパクト表示・通知データ生成
- **副作用・OS境界（App層／プロトコル背後へ隔離）**:
  - `ScreenDetector`: `NSScreen` からのディスプレイ情報取得
  - `NotchPanel` / `NotchWindowController`: `NSPanel` の生成・レベル設定・表示切替
  - `MouseTracker`: `NSEvent` グローバル／ローカルマウス監視
  - `PomodoroStore`: 1秒周期の `Task.sleep` によるタイマー駆動
  - `SystemSoundPlayer`: `NSSound` による効果音再生

## 4. ディレクトリ構成

```text
minimal-notch/
├── GEMINI.md
├── README.md
├── Package.swift
├── docs/
│   ├── SPEC.md
│   └── ARCHITECTURE.md
├── scripts/
│   └── build-app.sh             # .app バンドル生成・アドホック署名・インストール
├── Sources/
│   ├── MinimalNotchCore/
│   │   ├── Geometry/
│   │   │   └── NotchGeometry.swift
│   │   ├── Protocol/
│   │   │   └── NotchModels.swift
│   │   └── State/
│   │       └── NotchStateMachine.swift
│   ├── MinimalNotchWidgets/
│   │   ├── NotchWidget.swift
│   │   └── Pomodoro/
│   │       ├── PomodoroEngine.swift
│   │       ├── PomodoroStore.swift
│   │       ├── PomodoroView.swift
│   │       └── PomodoroWidget.swift
│   └── MinimalNotchApp/
│       ├── App/
│       │   ├── MinimalNotchApp.swift
│       │   └── NotchCoordinator.swift
│       ├── Audio/
│       │   └── SoundPlayer.swift
│       └── Window/
│           ├── MouseTracker.swift
│           ├── NotchPanel.swift
│           ├── NotchViews.swift
│           ├── NotchWindowController.swift
│           └── ScreenDetector.swift
└── Tests/
    ├── MinimalNotchCoreTests/
    │   ├── NotchGeometryTests.swift
    │   └── NotchStateMachineTests.swift
    └── MinimalNotchWidgetsTests/
        └── PomodoroEngineTests.swift
```

## 5. 将来のタブ拡張ポイント

将来「タブごとに複数ウィジェットを配置する」機能を追加する際は、以下の最小変更で拡張できるよう設計する。

- `MinimalNotchCore` に `NotchTab`（`id`, `title`, `widgetIDs`）と選択中タブ状態を追加。
- `MinimalNotchApp` の `NotchExpandedContainerView` に、タブが 2 つ以上ある時だけ表示されるタブバー層を挟む。
- 各ウィジェット（`MinimalNotchWidgets`）はタブの存在を知らず、単体ウィジェットのまま変更不要で動作する。
