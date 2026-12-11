import Foundation
import Testing
@testable import MinimalNotchWidgets

private actor MockThemeApplier: ThemeTargetApplying {
    private(set) var appliedCalls: [(ThemePreset, Set<ThemeTarget>)] = []
    private let reports: [ThemeTargetReport]

    init(reports: [ThemeTargetReport] = []) {
        self.reports = reports
    }

    func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async -> [ThemeTargetReport] {
        appliedCalls.append((preset, targets))
        return reports
    }
}

private actor RecordedCommands {
    private(set) var calls: [(String, [String])] = []

    func record(_ executablePath: String, _ arguments: [String]) {
        calls.append((executablePath, arguments))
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

    @Test("MacOSThemeTargetApplier が Ghostty / VS Code / Neovim のファイル更新とライブ反映を行う")
    func applierUpdatesFilesAndLiveReloadsTargets() async throws {
        let fileManager = FileManager.default
        let tempHome = fileManager.temporaryDirectory
            .appendingPathComponent("minimal-notch-theme-test-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: tempHome) }

        let ghosttyDir = tempHome.appendingPathComponent(".config/ghostty")
        let vscodeDir = tempHome.appendingPathComponent("Library/Application Support/Code/User")
        let extensionsDir = tempHome.appendingPathComponent(".vscode/extensions/catppuccin.catppuccin-vsc-3.19.0")
        let nvimPluginsDir = tempHome.appendingPathComponent(".config/nvim/lua/plugins")
        let nvimLazyDir = tempHome.appendingPathComponent(".local/share/nvim/lazy/catppuccin")
        let socketRoot = tempHome.appendingPathComponent("tmp/nvim.tester/abc123")

        for dir in [ghosttyDir, vscodeDir, extensionsDir, nvimPluginsDir, nvimLazyDir, socketRoot] {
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
                return ProcessExecutionResult(terminationStatus: 0)
            },
            isProcessAlive: { pid in pid == 4242 },
            isExecutableFile: { $0 == "/opt/homebrew/bin/nvim" }
        )

        let reports = await applier.apply(
            preset: .catppuccinLatte,
            targets: [.ghostty, .vscode, .neovim, .macOSAppearance]
        )

        #expect(reports == [
            ThemeTargetReport(target: .ghostty, outcome: .applied),
            ThemeTargetReport(target: .vscode, outcome: .applied),
            ThemeTargetReport(target: .neovim, outcome: .applied),
            ThemeTargetReport(target: .macOSAppearance, outcome: .applied),
        ])

        #expect(try String(contentsOf: ghosttyConfig, encoding: .utf8) == "theme = Catppuccin Latte\n")
        #expect(try String(contentsOf: vscodeSettings, encoding: .utf8).contains("\"workbench.colorTheme\": \"Catppuccin Latte\""))
        #expect(try String(contentsOf: nvimColorscheme, encoding: .utf8).contains("colorscheme = \"catppuccin-latte\""))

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

        // 未導入プラグイン（Rosé Pine）を選んだ場合は警告を返す
        let roseReports = await applier.apply(preset: .rosePine, targets: [.vscode, .neovim])
        #expect(roseReports == [
            ThemeTargetReport(target: .vscode, outcome: .appliedWithWarning("VS Code: mvllow.rose-pine 未導入")),
            ThemeTargetReport(target: .neovim, outcome: .appliedWithWarning("Neovim: rose-pine 未導入")),
        ])
    }

    // MARK: - Store

    @Test("ThemeSwitcherStore でテーマ選択すると設定永続化と非同期適用が動く")
    @MainActor
    func storePersistsPreferencesAndAppliesSelectedTheme() async {
        let mockApplier = MockThemeApplier(reports: [
            ThemeTargetReport(target: .ghostty, outcome: .applied),
            ThemeTargetReport(target: .vscode, outcome: .applied),
            ThemeTargetReport(target: .neovim, outcome: .applied),
            ThemeTargetReport(target: .macOSAppearance, outcome: .applied),
        ])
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
}
