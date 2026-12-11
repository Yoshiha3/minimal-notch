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
| `MinimalNotchCore` | Foundation / CoreGraphics（AppKit・SwiftUI非依存） | ノッチ領域計算（タブ別サイズ対応）、開閉・ピン留め・タブ選択状態マシン、データモデル | `MinimalNotchCoreTests`（主要対象） |
| `MinimalNotchWidgets` | `MinimalNotchCore`, SwiftUI, Observation, Darwin / IOKit | `NotchWidget` プロトコル、各ウィジェットの純粋ロジック・OS 計測層・SwiftUI View | `MinimalNotchWidgetsTests`（ロジック対象） |
| `MinimalNotchApp` | `MinimalNotchCore`, `MinimalNotchWidgets`, AppKit, SwiftUI, ScreenCaptureKit | アプリ起動、物理ノッチ画面検出、`NSPanel` 制御、マウス座標監視、画面キャプチャ・円形リビール演出、効果音再生、タブ・ウィジェット登録 | 手動確認（薄いシェルに留める） |

## 2. エントリーポイントからの呼び出しツリー

アプリ起動から描画・イベント処理・終了までの大まかな処理フローです。

```text
MinimalNotchEntry (@main)
 └─ AppDelegate.applicationDidFinishLaunching()
     ├─ NSApp.setActivationPolicy(.accessory)                  // Dock非表示で常駐
     ├─ PomodoroWidget(config:onConfigChanged:)                // UserDefaults連携で設定復元・保存
     ├─ SystemMonitorWidget()                                  // システムモニタウィジェット生成
     ├─ AntigravityUsageWidget()                               // Antigravityクォータウィジェット生成
     ├─ ThemeSwitcherWidget(preferences:onPreferencesChanged:) // テーマ切替ウィジェット生成・前回テーマ復元
     ├─ [NotchTab] 定義（ポモドーロ / システム / Antigravity / テーマ） // タブ別の展開サイズ
     └─ NotchCoordinator.start()                               // 全体オーケストレーション
         ├─ bindWidgets()                                      // ウィジェットのコンパクト更新・通知を購読
         ├─ refreshScreenLayout()
         │   ├─ ScreenDetector.detectNotchLayout(expandedSize:)// 物理ノッチ搭載画面を検出
         │   │   └─ NotchGeometry.calculate(screen:config:expandedSize:) // [Core純粋関数]
         │   └─ NotchWindowController.updateLayout()           // 非アクティブNotchPanel配置（最大サイズ固定・余白ヒット透過）
         │       ├─ expandedPanel (NotchExpandedContainerView) // タブバー + ピン留め + 終了メニュー + ウィジェット
         │       └─ compactPanel (CompactRightStatusView)      // ノッチ右側・背景なしパネル
         ├─ observeScreenChanges()                             // ディスプレイ構成変更時にレイアウト再計算
         ├─ MouseTracker.start()                               // グローバル＋ローカルのマウス位置監視
         │   └─ handleMouseMoved(to:)
         │       ├─ NotchGeometry.hitTest(point:layout:mode:)  // [Core純粋関数] ホバー判定（最上端含む）
         │       └─ dispatch(.hoverChanged(_))
         ├─ onSelectTab -> dispatch(.selectTab(_))             // タブ切替 + レイアウト再計算
         ├─ onTogglePin -> dispatch(.togglePin)                // ピン留め状態切替（ホバー離脱でも展開維持）
         │   ├─ NotchStateMachine.reduce(state:event:)         // [Core純粋関数] 4状態・ピン留め・タブ状態遷移
         │   ├─ NotchWindowController.render(state:)           // 状態に応じてパネル表示・マウス透過を更新
         │   └─ handleEffect(_:)                               // 効果音再生・通知自動クローズのスケジュール管理
         │       └─ SystemSoundPlayer.playNotification()
         └─ onQuit -> NSApp.terminate(nil)                     // 展開ノッチ内メニュー／右クリックから終了
```

### ポモドーロウィジェット内部の処理ツリー

```text
PomodoroWidget (NotchWidget)
 ├─ PomodoroView (SwiftUI)                                     // 展開時のタイマー表示・操作ボタン・時間編集モード
 └─ PomodoroStore (@Observable / 薄い状態保持＋1秒Tick駆動)
     ├─ send(action)                                           // start / pause / toggleStartPause / reset / switchPhase / adjustDuration / tick
     │   ├─ PomodoroEngine.reduce(state:action:)               // [純粋関数] 残時間計算・時間調整・00:00での自動フェーズ移行
     │   ├─ PomodoroEngine.compactItem(for:)                   // [純粋関数] running/paused時のみ右側コンパクトデータ生成
     │   └─ PomodoroEngine.notification(for:config:)           // [純粋関数] 00:00到達時の通知モデル生成
     ├─ onConfigChanged -> PomodoroConfig.save(to: .standard)  // UserDefaultsへ設定保存
     └─ onCompactItemChanged / onNotification -> NotchCoordinator
```

### システムモニタウィジェット内部の処理ツリー

```text
SystemMonitorWidget (NotchWidget)
 ├─ SystemMonitorView (SwiftUI)                                // CPU・メモリ・GPU・バッテリー の4オープンアークゲージ（Caelestia Shell風）
 └─ SystemMonitorStore (@Observable / 1.5秒周期サンプリング)
     ├─ sampleOnce()
     │   ├─ SystemMetricsProviding (MacOSSystemMetricsProvider)// [OS境界] Mach (CPU/Memory) + IOKit (GPU) + IOKit.ps (Battery) 読み取り
     │   └─ SystemMonitorEngine                                // [純粋関数] 差分計算・バッテリー状態/残時間フォーマット・履歴・負荷判定
     └─ snapshot / cpuHistory / memoryHistory / gpuHistory
```

### Antigravity クォータウィジェット内部の処理ツリー

```text
AntigravityUsageWidget (NotchWidget)
 ├─ AntigravityUsageView (SwiftUI)                             // Gemini・Claude/GPT の2グループ×2オープンアークゲージ＋更新ヘッダー
 └─ AntigravityUsageStore (@Observable / 5分周期更新＋1分カウントダウン更新)
     ├─ refreshNow()
     │   ├─ AntigravityUsageProviding (CLIAGYUsageProvider)    // [OS境界] `agy usage --json` を非同期サブプロセス実行
     │   └─ AntigravityUsageEngine                             // [純粋関数] JSON解析・パス解決・カウントダウン整形・残量重要度判定
     └─ snapshot / isRefreshing / lastUpdatedAt / errorMessage / now
```

### テーマ切り替えウィジェット内部の処理ツリー

```text
ThemeSwitcherWidget (NotchWidget)
 ├─ ThemeSwitcherView (SwiftUI)                                // アプリ対象・OS外観追従トグル＋5ファミリー12テーマの4列グリッド
 └─ ThemeSwitcherStore (@Observable / 選択状態・対象トグル管理)
     └─ selectTheme(_:)
         ├─ AnimatedThemeTargetApplier (ThemeTargetApplying)   // [デコレータ] 画面キャプチャ→適用→安定待機→円形リビールの制御
         │   ├─ ThemeRevealGeometry                            // [純粋関数] ノッチ起点・ローカル座標・最大半径・待機時間・所要時間計算
         │   ├─ ThemeTransitionPerforming (ThemeRevealTransitionController) // [App層OS境界] ScreenCaptureKit + CAShapeLayer円形リビール
         │   └─ MacOSThemeTargetApplier                        // [OS境界] Ghostty / VS Code / Neovim / macOS外観 へ非同期適用
         │       └─ ThemeConfigEngine                          // [純粋関数] Ghostty/JSONC/Lua安全置換・ソケットPID解析・AppleScript生成
         └─ onPreferencesChanged -> ThemeSwitcherPreferences.save(to: .standard)
```

## 3. 純粋ロジックと副作用の境界

テスト容易性を高めるため、以下のように責務を明確に分ける。

- **純粋関数・値型（ユニットテスト必須）**:
  - `NotchGeometry`: 画面フレーム・`safeAreaInsets`・左右補助領域・タブ別展開サイズから物理ノッチ矩形、右側コンパクト領域、展開・通知パネル矩形、固定ウィンドウ矩形、ヒット判定を計算
  - `NotchStateMachine`: `(現在状態, イベント) -> (次状態, 発行エフェクト)` の状態遷移（ホバー・ピン留め・タブ選択・通知）
  - `PomodoroEngine` / `PomodoroConfig`: `(タイマー状態, アクション/経過秒) -> (次状態, 完了イベント?)` の計算、時間調整・範囲クランプ・バリデーション、`MM:SS` フォーマット、コンパクト表示・通知データ生成
  - `SystemMonitorEngine`: CPU ティック差分・メモリページ使用量・GPU 使用率・バッテリー残量/状態/残時間フォーマット・履歴バッファ・負荷レベル判定
  - `AntigravityUsageEngine`: `agy usage --json` の JSON 解析・バケット並び替え・CLI パス解決・リセットカウントダウン整形・残量重要度判定
  - `ThemeConfigEngine` / `ThemePreset` / `ThemeRevealGeometry`: Ghostty 設定の `theme = ...` 置換、VS Code JSONC のコメント・書式を保持したキー更新、LazyVim `colorscheme.lua` の置換、Neovim ソケット PID 解析・ライブ切替式生成、macOS 外観切替 AppleScript 生成、円形リビールの幾何・タイミング計算
- **副作用・OS境界（App層／プロトコル背後へ隔離）**:
  - `ScreenDetector`: `NSScreen` からのディスプレイ情報取得
  - `NotchPanel` / `NotchWindowController`: `NSPanel` の生成・レベル設定・表示切替・最大サイズ固定枠管理・余白クリック透過
  - `MouseTracker`: `NSEvent` グローバル／ローカルマウス監視
  - `PomodoroStore` / `PomodoroConfig.load/save`: 1秒周期の `Task.sleep` によるタイマー駆動、`UserDefaults` への設定永続化
  - `MacOSSystemMetricsProvider` / `SystemMonitorStore`: Mach / IOKit / IOKit.ps 読み取りと 1.5 秒周期サンプリング
  - `CLIAGYUsageProvider` / `AntigravityUsageStore`: `agy usage --json` 非同期実行（タイムアウト・キャンセル制御）と 5 分周期更新
  - `MacOSThemeTargetApplier` / `ThemeSwitcherStore` / `AnimatedThemeTargetApplier`: 設定ファイル読み書き・`pkill -USR2`・`nvim --server --remote-expr`・`osascript`・`UserDefaults` 永続化・トランジション進行管理
  - `ThemeRevealTransitionController`: `ScreenCaptureKit` による画面キャプチャと `NSPanel` / `CAShapeLayer` の円形リビール演出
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
│   │   ├── Shared/
│   │   │   └── CaelestiaComponents.swift
│   │   ├── AntigravityUsage/
│   │   │   ├── AntigravityUsageEngine.swift
│   │   │   ├── AntigravityUsageProvider.swift
│   │   │   ├── AntigravityUsageStore.swift
│   │   │   ├── AntigravityUsageView.swift
│   │   │   └── AntigravityUsageWidget.swift
│   │   ├── Pomodoro/
│   │   │   ├── PomodoroEngine.swift
│   │   │   ├── PomodoroStore.swift
│   │   │   ├── PomodoroView.swift
│   │   │   └── PomodoroWidget.swift
│   │   ├── SystemMonitor/
│   │   │   ├── SystemMetricsProvider.swift
│   │   │   ├── SystemMonitorEngine.swift
│   │   │   ├── SystemMonitorStore.swift
│   │   │   ├── SystemMonitorView.swift
│   │   │   └── SystemMonitorWidget.swift
│   │   └── ThemeSwitcher/
│   │       ├── ThemeConfigEngine.swift
│   │       ├── ThemePreset.swift
│   │       ├── ThemeSwitcherStore.swift
│   │       ├── ThemeSwitcherView.swift
│   │       ├── ThemeSwitcherWidget.swift
│   │       ├── ThemeTargetApplier.swift
│   │       └── ThemeTransition.swift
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
│           ├── ScreenDetector.swift
│           └── ThemeRevealTransitionController.swift
└── Tests/
    ├── MinimalNotchCoreTests/
    │   ├── NotchGeometryTests.swift
    │   └── NotchStateMachineTests.swift
    └── MinimalNotchWidgetsTests/
        ├── AntigravityUsageTests.swift
        ├── PomodoroEngineTests.swift
        ├── SystemMonitorEngineTests.swift
        └── ThemeSwitcherTests.swift
```

## 5. マルチタブ構成と拡張ポイント

- `MinimalNotchCore` の `NotchTab`（`id`, `title`, `iconName`, `widgetIDs`, `expandedSize`）でタブと表示サイズを定義する。
- `MinimalNotchApp` の `AppDelegate` でウィジェットと `NotchTab` を組み立てて `NotchCoordinator` に渡すだけで、新しいタブの追加や 1 タブ内への複数ウィジェット配置が行える。
- 各ウィジェット（`MinimalNotchWidgets`）はタブの存在を知らず、単体ウィジェットのまま再利用できる。
