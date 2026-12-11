import CoreGraphics
import Foundation
import Testing
@testable import MinimalNotchWidgets

private actor MockThemeApplier: ThemeTargetApplying {
    private(set) var appliedCalls: [(ThemePreset, Set<ThemeTarget>)] = []

    func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async {
        appliedCalls.append((preset, targets))
    }
}

private actor RecordedCommands {
    private(set) var calls: [(String, [String])] = []

    func record(_ executablePath: String, _ arguments: [String]) {
        calls.append((executablePath, arguments))
    }
}

private actor RecordedEvents {
    private(set) var events: [String] = []

    func append(_ event: String) {
        events.append(event)
    }
}

private final class StubTransitionSession: ThemeTransitionSession {
    private let events: RecordedEvents

    init(events: RecordedEvents) {
        self.events = events
    }

    func revealAndFinish() async {
        await events.append("reveal")
    }

    func cancel() async {
        await events.append("cancel")
    }
}

private final class StubTransitionPerformer: ThemeTransitionPerforming {
    private let events: RecordedEvents
    private let shouldCreateSession: Bool

    init(events: RecordedEvents, shouldCreateSession: Bool) {
        self.events = events
        self.shouldCreateSession = shouldCreateSession
    }

    func prepareTransition() async -> (any ThemeTransitionSession)? {
        await events.append("prepare")
        guard shouldCreateSession else { return nil }
        return StubTransitionSession(events: events)
    }
}

private actor EventRecordingApplier: ThemeTargetApplying {
    private let events: RecordedEvents

    init(events: RecordedEvents) {
        self.events = events
    }

    func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async {
        await events.append("apply:\(preset.id)")
    }
}

@Suite("ThemeSwitcher")
struct ThemeSwitcherTests {
    // MARK: - Presets

    @Test("全5ファミリー12プリセットのダーク・ライト定義と各アプリ名が整合している")
    func presetsContainBothFamiliesAndAppearances() {
        let presets = ThemePreset.allPresets
        #expect(presets.count == 12)
        #expect(Set(presets.map(\.id)).count == presets.count)
        #expect(presets.filter { $0.family == .catppuccin }.count == 4)
        #expect(presets.filter { $0.family == .rosePine }.count == 3)
        #expect(presets.filter { $0.family == .nord }.count == 1)
        #expect(presets.filter { $0.family == .everforest }.count == 2)
        #expect(presets.filter { $0.family == .gruvbox }.count == 2)
        #expect(presets.filter { $0.appearance == .dark }.count == 8)
        #expect(presets.filter { $0.appearance == .light }.count == 4)
        #expect(ThemePreset.catppuccinFrappe.ghosttyThemeName == "Catppuccin Frappe")
        #expect(ThemePreset.catppuccinFrappe.vscodeThemeName == "Catppuccin Frappé")
        #expect(ThemePreset.catppuccinFrappe.neovimColorscheme == "catppuccin-frappe")
        #expect(ThemePreset.rosePineDawn.neovimColorscheme == "rose-pine-dawn")
        #expect(ThemePreset.nord.ghosttyThemeName == "Nord")
        #expect(ThemePreset.nord.vscodeThemeName == "Nord")
        #expect(ThemePreset.nord.neovimColorscheme == "nord")
        #expect(ThemePreset.everforestDark.ghosttyThemeName == "Everforest Dark Med")
        #expect(ThemePreset.everforestLight.vscodeThemeName == "Everforest Light")
        #expect(ThemePreset.everforestLight.neovimColorscheme == "everforest")
        #expect(ThemePreset.gruvboxDark.vscodeThemeName == "Gruvbox Dark Medium")
        #expect(ThemePreset.gruvboxLight.ghosttyThemeName == "Gruvbox Light")
        #expect(ThemePreset.gruvboxLight.neovimColorscheme == "gruvbox")
    }

    // MARK: - Ghostty Config

    @Test("Ghostty 設定の既存 theme 行をコメントを壊さず差し替える")
    func updatesExistingGhosttyThemeLine() {
        let original = """
        # theme = old-comment
        font-size = 14
        theme = dark:Catppuccin Frappe,light:Catppuccin Latte
        window-padding-x = 8
        """

        let updated = ThemeConfigEngine.updateGhosttyConfig(original, themeName: "Rose Pine Dawn")
        let expected = """
        # theme = old-comment
        font-size = 14
        theme = Rose Pine Dawn
        window-padding-x = 8
        """
        #expect(updated == expected)
    }

    @Test("Ghostty 設定に theme 行が無い場合は末尾へ追記する")
    func appendsGhosttyThemeLineWhenMissing() {
        let original = "font-size = 14\n"
        let updated = ThemeConfigEngine.updateGhosttyConfig(original, themeName: "Catppuccin Mocha")
        #expect(updated == "font-size = 14\ntheme = Catppuccin Mocha\n")
    }

    @Test("Ghostty 設定が空文字の場合は theme 行を生成する")
    func createsGhosttyThemeLineForEmptyContent() {
        let updated = ThemeConfigEngine.updateGhosttyConfig("", themeName: "Rose Pine")
        #expect(updated == "theme = Rose Pine\n")
    }

    // MARK: - VS Code JSONC

    @Test("VS Code JSONC のコメントとフォーマットを保ったままテーマと autoDetect を更新する")
    func updatesVSCodeJSONCPreservingComments() {
        let original = """
        {
            // エディタ設定
            "editor.fontSize": 14,
            "window.autoDetectColorScheme": true, // ダークモードの場合に適用される配色テーマ
            "workbench.colorTheme": "Catppuccin Mocha",
            "workbench.preferredLightColorTheme": "Catppuccin Latte",
            "workbench.preferredDarkColorTheme": "Catppuccin Frappé",
            /* ネスト内の同名キーは書き換えない */
            "nested": {
                "workbench.colorTheme": "Do Not Touch"
            }
        }
        """

        let updated = ThemeConfigEngine.updateVSCodeSettings(
            original,
            themeName: "Rosé Pine Dawn",
            appearance: .light
        )

        #expect(updated.contains("// エディタ設定"))
        #expect(updated.contains("\"window.autoDetectColorScheme\": false, // ダークモードの場合に適用される配色テーマ"))
        #expect(updated.contains("\"workbench.colorTheme\": \"Rosé Pine Dawn\","))
        #expect(updated.contains("\"workbench.preferredLightColorTheme\": \"Rosé Pine Dawn\","))
        #expect(updated.contains("\"workbench.preferredDarkColorTheme\": \"Catppuccin Frappé\","))
        #expect(updated.contains("\"workbench.colorTheme\": \"Do Not Touch\""))
    }

    @Test("VS Code JSONC に workbench.colorTheme が存在しない場合は行末コメントを壊さず挿入する")
    func insertsColorThemeWhenMissingWithTrailingComment() {
        let original = """
        {
            "editor.fontSize": 14 // keep comment
        }
        """

        let updated = ThemeConfigEngine.updateVSCodeSettings(
            original,
            themeName: "Catppuccin Mocha",
            appearance: .dark
        )

        #expect(updated.contains("\"editor.fontSize\": 14, // keep comment"))
        #expect(updated.contains("    \"workbench.colorTheme\": \"Catppuccin Mocha\""))
    }

    @Test("空の VS Code 設定ファイルから有効な JSON を生成する")
    func createsVSCodeJSONFromEmptyContent() {
        let updated = ThemeConfigEngine.updateVSCodeSettings(
            "",
            themeName: "Rosé Pine",
            appearance: .dark
        )

        #expect(updated.contains("\"workbench.colorTheme\": \"Rosé Pine\""))
    }

    // MARK: - Neovim (LazyVim)

    @Test("LazyVim colorscheme.lua の colorscheme 行と background 行をコメントを保って差し替える")
    func updatesNeovimColorschemePreservingComments() {
        let original = """
        return {
          {
            "neanias/everforest-nvim",
          },
          {
            "LazyVim/LazyVim",
            init = function()
              vim.o.background = "dark"
            end,
            opts = {
              -- colorscheme = "tokyonight",
              colorscheme = "catppuccin", -- active theme
              -- background = "hard",
            },
          },
        }
        """

        let updated = ThemeConfigEngine.updateNeovimColorscheme(
            original,
            colorschemeName: "everforest",
            appearance: .light
        )
        let expected = """
        return {
          {
            "neanias/everforest-nvim",
          },
          {
            "LazyVim/LazyVim",
            init = function()
              vim.o.background = "light"
            end,
            opts = {
              -- colorscheme = "tokyonight",
              colorscheme = "everforest", -- active theme
              -- background = "hard",
            },
          },
        }
        """
        #expect(updated == expected)
    }

    @Test("Neovim のシングルクォート形式・空ファイル・未定義ファイルを正しく扱う")
    func handlesNeovimSingleQuoteEmptyAndMissingLines() {
        let singleQuoted = "  colorscheme = 'catppuccin-latte',\n"
        #expect(
            ThemeConfigEngine.updateNeovimColorscheme(singleQuoted, colorschemeName: "rose-pine-dawn")
                == "  colorscheme = 'rose-pine-dawn',\n"
        )

        let generated = ThemeConfigEngine.updateNeovimColorscheme("", colorschemeName: "catppuccin-mocha")
        #expect(generated?.contains("colorscheme = \"catppuccin-mocha\"") == true)

        let missing = "return { { \"folke/which-key.nvim\" } }\n"
        #expect(ThemeConfigEngine.updateNeovimColorscheme(missing, colorschemeName: "catppuccin-mocha") == nil)
    }

    @Test("Neovim ソケットPIDパース・実行ファイル解決・ライブ切替コマンド生成が正しく動く")
    func parsesNeovimSocketPIDAndBuildsLiveReloadExpression() {
        #expect(ThemeConfigEngine.parseNeovimSocketPID(fileName: "nvim.37090.0") == 37090)
        #expect(ThemeConfigEngine.parseNeovimSocketPID(fileName: "other.123.0") == nil)
        #expect(ThemeConfigEngine.parseNeovimSocketPID(fileName: "nvim.abc.0") == nil)

        #expect(
            ThemeConfigEngine.neovimLiveReloadExpression(colorschemeName: "catppuccin-latte", appearance: .light)
                == "execute('set background=light | silent! colorscheme catppuccin-latte')"
        )
        #expect(
            ThemeConfigEngine.neovimLiveReloadExpression(colorschemeName: "rose-pine-main", appearance: .dark)
                == "execute('set background=dark | silent! colorscheme rose-pine-main')"
        )

        let resolved = ThemeConfigEngine.resolveNeovimExecutablePath(
            environment: ["PATH": "/usr/bin:/bin"],
            fileExists: { $0 == "/opt/homebrew/bin/nvim" }
        )
        #expect(resolved == "/opt/homebrew/bin/nvim")
    }

    // MARK: - macOS Appearance

    @Test("テーマのライト・ダークに応じて macOS 外観切替 AppleScript を生成する")
    func buildsMacOSAppearanceAppleScript() {
        #expect(
            ThemeConfigEngine.macOSAppearanceScript(for: .dark)
                == "tell application \"System Events\" to tell appearance preferences to set dark mode to true"
        )
        #expect(
            ThemeConfigEngine.macOSAppearanceScript(for: .light)
                == "tell application \"System Events\" to tell appearance preferences to set dark mode to false"
        )
    }

    // MARK: - Applier Integration (Isolated Temp Dir)

    @Test("MacOSThemeTargetApplier が Ghostty / VS Code / Neovim / OS外観を並列適用する")
    func applierUpdatesFilesAndLiveReloadsTargets() async throws {
        let fileManager = FileManager.default
        let tempHome = fileManager.temporaryDirectory
            .appendingPathComponent("minimal-notch-theme-test-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: tempHome) }

        let ghosttyDir = tempHome.appendingPathComponent(".config/ghostty")
        let vscodeDir = tempHome.appendingPathComponent("Library/Application Support/Code/User")
        let nvimPluginsDir = tempHome.appendingPathComponent(".config/nvim/lua/plugins")
        let socketRoot = tempHome.appendingPathComponent("tmp/nvim.tester/abc123")

        for dir in [ghosttyDir, vscodeDir, nvimPluginsDir, socketRoot] {
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let ghosttyConfig = ghosttyDir.appendingPathComponent("config")
        let vscodeSettings = vscodeDir.appendingPathComponent("settings.json")
        let nvimColorscheme = nvimPluginsDir.appendingPathComponent("colorscheme.lua")
        let liveSocket = socketRoot.appendingPathComponent("nvim.4242.0")
        let staleSocket = socketRoot.appendingPathComponent("nvim.9999.0")

        try "theme = Catppuccin Mocha\n".write(to: ghosttyConfig, atomically: true, encoding: .utf8)
        try "{\n    \"workbench.colorTheme\": \"Catppuccin Mocha\"\n}\n".write(
            to: vscodeSettings,
            atomically: true,
            encoding: .utf8
        )
        try """
        return {
          {
            "LazyVim/LazyVim",
            init = function()
              vim.o.background = "dark"
            end,
            opts = {
              colorscheme = "catppuccin",
            },
          },
        }
        """.write(to: nvimColorscheme, atomically: true, encoding: .utf8)
        try Data().write(to: liveSocket)
        try Data().write(to: staleSocket)

        let recorded = RecordedCommands()
        let applier = MacOSThemeTargetApplier(
            homeDirectory: tempHome,
            socketSearchDirectories: [tempHome.appendingPathComponent("tmp/nvim.tester")],
            environment: ["PATH": "/usr/bin"],
            runProcess: { executable, args in
                await recorded.record(executable, args)
            },
            isProcessAlive: { pid in pid == 4242 },
            isExecutableFile: { $0 == "/opt/homebrew/bin/nvim" }
        )

        await applier.apply(
            preset: .catppuccinLatte,
            targets: [.ghostty, .vscode, .neovim, .macOSAppearance]
        )

        #expect(try String(contentsOf: ghosttyConfig, encoding: .utf8) == "theme = Catppuccin Latte\n")
        #expect(try String(contentsOf: vscodeSettings, encoding: .utf8).contains("\"workbench.colorTheme\": \"Catppuccin Latte\""))
        let updatedNvim = try String(contentsOf: nvimColorscheme, encoding: .utf8)
        #expect(updatedNvim.contains("colorscheme = \"catppuccin-latte\""))
        #expect(updatedNvim.contains("vim.o.background = \"light\""))

        let calls = await recorded.calls
        let resolvedLiveSocketPath = liveSocket.resolvingSymlinksInPath().path
        let resolvedStaleSocketPath = staleSocket.resolvingSymlinksInPath().path
        #expect(calls.contains { $0.0 == "/usr/bin/pkill" && $0.1 == ["-USR2", "-x", "ghostty"] })
        #expect(calls.contains {
            $0.0 == "/opt/homebrew/bin/nvim" &&
            $0.1 == [
                "--server",
                resolvedLiveSocketPath,
                "--remote-expr",
                "execute('set background=light | silent! colorscheme catppuccin-latte')",
            ]
        })
        #expect(calls.contains {
            $0.0 == "/usr/bin/osascript" &&
            $0.1 == [
                "-e",
                "tell application \"System Events\" to tell appearance preferences to set dark mode to false",
            ]
        })
        // 死んだ PID のソケットには送らない
        #expect(!calls.contains { $0.1.contains(resolvedStaleSocketPath) })
    }

    // MARK: - Store

    @Test("ThemeSwitcherStore でテーマ選択すると設定永続化と非同期適用が動く")
    @MainActor
    func storePersistsPreferencesAndAppliesSelectedTheme() async {
        let mockApplier = MockThemeApplier()
        var savedPreferences: ThemeSwitcherPreferences?

        let store = ThemeSwitcherStore(
            preferences: .default,
            applier: mockApplier,
            onPreferencesChanged: { savedPreferences = $0 }
        )

        #expect(store.enabledTargets == [.ghostty, .vscode, .neovim])

        store.toggleTarget(.macOSAppearance)
        #expect(store.enabledTargets.contains(.macOSAppearance))

        let task = store.selectTheme(.rosePineMoon)

        #expect(store.selectedThemeID == ThemePreset.rosePineMoon.id)
        #expect(savedPreferences == ThemeSwitcherPreferences(
            selectedThemeID: ThemePreset.rosePineMoon.id,
            enabledTargets: [.ghostty, .vscode, .neovim, .macOSAppearance]
        ))

        await task.value

        let applied = await mockApplier.appliedCalls
        #expect(applied.count == 1)
        #expect(applied.first?.0 == .rosePineMoon)
        #expect(applied.first?.1 == [.ghostty, .vscode, .neovim, .macOSAppearance])
    }

    // MARK: - Circular Reveal Transition Geometry & Orchestration

    @Test("ThemeRevealGeometry がノッチ起点・ローカル座標・最大半径・所要時間を正しく算出する")
    func calculatesRevealGeometryForSingleAndMultiDisplay() {
        let primaryFrame = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let externalFrame = CGRect(x: 1512, y: 0, width: 1920, height: 1080)
        let notchRect = CGRect(x: 656, y: 950, width: 200, height: 32)

        let origin = ThemeRevealGeometry.notchOrigin(in: notchRect)
        #expect(origin == CGPoint(x: 756, y: 966))

        #expect(
            ThemeRevealGeometry.localOrigin(globalOrigin: origin, in: primaryFrame)
                == CGPoint(x: 756, y: 966)
        )
        #expect(
            ThemeRevealGeometry.localOrigin(globalOrigin: origin, in: externalFrame)
                == CGPoint(x: -756, y: 966)
        )

        let singleMax = ThemeRevealGeometry.maxRadius(from: origin, covering: [primaryFrame])
        #expect(abs(singleMax - hypot(756, 966)) < 0.001)

        let multiMax = ThemeRevealGeometry.maxRadius(
            from: origin,
            covering: [primaryFrame, externalFrame]
        )
        let expectedMulti: CGFloat = hypot(3432 - 756, 0 - 966)
        #expect(abs(multiMax - expectedMulti) < 0.001)
        #expect(ThemeRevealGeometry.maxRadius(from: origin, covering: []) == 0)

        #expect(ThemeRevealGeometry.revealDuration(forMaxRadius: 1200) == ThemeRevealGeometry.baseRevealDuration)
        let extended = ThemeRevealGeometry.revealDuration(forMaxRadius: 2600)
        #expect(extended > ThemeRevealGeometry.baseRevealDuration)
        #expect(extended <= ThemeRevealGeometry.maxRevealDuration)
        #expect(ThemeRevealGeometry.revealDuration(forMaxRadius: 10_000) == ThemeRevealGeometry.maxRevealDuration)
    }

    @Test("ThemeRevealGeometry.settleDelay が対象ターゲットに応じて待機時間を切り替える")
    func computesSettleDelayByTargets() {
        #expect(ThemeRevealGeometry.settleDelay(for: []) == .zero)
        #expect(ThemeRevealGeometry.settleDelay(for: [.ghostty, .neovim]) == .milliseconds(120))
        #expect(ThemeRevealGeometry.settleDelay(for: [.ghostty, .vscode]) == .milliseconds(260))
        #expect(ThemeRevealGeometry.settleDelay(for: [.vscode, .macOSAppearance]) == .milliseconds(320))
    }

    @Test("AnimatedThemeTargetApplier が準備→適用→待機→リビールの順で実行する")
    func animatedApplierRunsTransitionLifecycleInOrder() async {
        let events = RecordedEvents()
        let applier = AnimatedThemeTargetApplier(
            base: EventRecordingApplier(events: events),
            transitionPerformer: StubTransitionPerformer(events: events, shouldCreateSession: true),
            sleep: { delay in
                await events.append("sleep:\(delay)")
            }
        )

        await applier.apply(preset: .nord, targets: [.ghostty, .vscode])

        let recorded = await events.events
        #expect(recorded == [
            "prepare",
            "apply:nord",
            "sleep:\(Duration.milliseconds(260))",
            "reveal",
        ])
    }

    @Test("AnimatedThemeTargetApplier はキャプチャ不可時にフォールバックし、空ターゲット時は何もしない")
    func animatedApplierFallbacksWhenSessionUnavailableAndSkipsEmptyTargets() async {
        let events = RecordedEvents()
        let applier = AnimatedThemeTargetApplier(
            base: EventRecordingApplier(events: events),
            transitionPerformer: StubTransitionPerformer(events: events, shouldCreateSession: false),
            sleep: { _ in
                await events.append("sleep")
            }
        )

        await applier.apply(preset: .catppuccinMocha, targets: [])
        #expect(await events.events == [])

        await applier.apply(preset: .catppuccinMocha, targets: [.ghostty])
        #expect(await events.events == ["prepare", "apply:catppuccin-mocha"])
    }

    @Test("AnimatedThemeTargetApplier は待機中キャンセル時にセッションを確実に破棄する")
    func animatedApplierCancelsSessionWhenSleepThrows() async {
        let events = RecordedEvents()
        let applier = AnimatedThemeTargetApplier(
            base: EventRecordingApplier(events: events),
            transitionPerformer: StubTransitionPerformer(events: events, shouldCreateSession: true),
            sleep: { _ in
                await events.append("sleep-cancelled")
                throw CancellationError()
            }
        )

        await applier.apply(preset: .gruvboxDark, targets: [.ghostty])

        let recorded = await events.events
        #expect(recorded == [
            "prepare",
            "apply:gruvbox-dark",
            "sleep-cancelled",
            "cancel",
        ])
    }
}
