# minimal-notch

macOS の物理ノッチ領域にマウスをホバーすると展開される、ミニマルなウィジェット UI アプリです。

## 特徴

- **完全ミニマルな常駐**: Dock アイコン・メニューバーアイコンを増やさず、待機時は画面上に何も表示しません。
- **ノッチ右側の背景なしコンパクト表示**: タイマー稼働中などのアクティブ時のみ、左側のアプリメニューと干渉しないノッチ右側へ背景なしで控えめに状態を表示します。
- **拡張しやすい疎結合設計**: コア（ノッチ制御・状態遷移）とウィジェットを分離し、純粋関数ベースでテストしやすい構造を目指します。
- **初期ウィジェット**: 25分集中 / 5分休憩を自動移行で繰り返すミニマルなポモドーロタイマーを搭載します。

## 動作環境

- macOS（物理ノッチ搭載ディスプレイ）
- Swift 6（Command Line Tools でビルド可能、Xcode 不要）

## 開発コマンド

以下のコマンドでビルド・テスト・起動を行います。

```bash
# ビルド
swift build

# ユニットテスト実行
swift test

# アプリ起動（開発用）
swift run

# .app バンドルを生成（dist/MinimalNotch.app）
./scripts/build-app.sh

# .app バンドルを生成して /Applications/MinimalNotch.app へ上書き＆自動再起動（初回インストール・アップデート兼用）
./scripts/build-app.sh --install
```

インストール後は Spotlight や `/Applications/MinimalNotch.app` から直接起動できます。ログイン時に自動起動したい場合は、macOS の「システム設定 → 一般 → ログイン項目」へ追加してください。

## ドキュメント

- [GEMINI.md](GEMINI.md): 設計原則・テスト方針・Git 運用ルール
- [docs/SPEC.md](docs/SPEC.md): 機能・UI・ウィジェットの詳細仕様
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): モジュール構成とエントリーポイントからの呼び出しツリー
