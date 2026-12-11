import Foundation
import Testing
@testable import MinimalNotchWidgets

private actor MockThemeApplier: ThemeTargetApplying {
    private(set) var appliedCalls: [(ThemePreset, Set<ThemeTarget>)] = []
    private(set) var resetChromeCallCount = 0
    private let reports: [ThemeTargetReport]
    private let resetOutcome: ThemeTargetOutcome

    init(
        reports: [ThemeTargetReport] = [],
        resetOutcome: ThemeTargetOutcome = .applied
    ) {
        self.reports = reports
        self.resetOutcome = resetOutcome
    }

    func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async -> [ThemeTargetReport] {
        appliedCalls.append((preset, targets))
        return reports
    }

    func resetChromeThemePolicy() async -> ThemeTargetOutcome {
        resetChromeCallCount += 1
        return resetOutcome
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

    @Test("Catppuccin と Rosé Pine のダーク・ライト両プリセットが定義されている")
    func presetsContainBothFamiliesAndAppearances() {
        let presets = ThemePreset.allPresets
        #expect(presets.count == 7)
        #expect(Set(presets.map(\.id)).count == presets.count)
        #expect(presets.filter { $0.family == .catppuccin }.count == 4)
        #expect(presets.filter { $0.family == .rosePine }.count == 3)
        #expect(presets.filter { $0.appearance == .dark }.count == 5)
        #expect(presets.filter { $0.appearance == .light }.count == 2)
        #expect(ThemePreset.catppuccinFrappe.ghosttyThemeName == "Catppuccin Frappe")
        #expect(ThemePreset.catppuccinFrappe.vscodeThemeName == "Catppuccin Frappé")
        #expect(ThemePreset.catppuccinLatte.notchPalette.isLightCardSurface == true)
        #expect(ThemePreset.rosePineDawn.notchPalette.isLightCardSurface == true)
        #expect(ThemePreset.rosePine.notchPalette.isLightCardSurface == false)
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

    // MARK: - Status Summary

    @Test("適用レポートのサマリーを優先度に応じて整形する")
    func summarizesApplyReportsBySeverity() {
        let success = ThemeConfigEngine.summarizeApplyReports(
            [
                ThemeTargetReport(target: .ghostty, outcome: .applied),
                ThemeTargetReport(target: .vscode, outcome: .applied),
            ],
            presetName: "Catppuccin Mocha"
        )
        #expect(success == ThemeStatusSummary(text: "Catppuccin Mocha → Ghostty・VS Code", level: .success))

        let warning = ThemeConfigEngine.summarizeApplyReports(
            [
                ThemeTargetReport(target: .ghostty, outcome: .applied),
                ThemeTargetReport(target: .vscode, outcome: .appliedWithWarning("VS Code: mvllow.rose-pine 未導入")),
            ],
            presetName: "Rosé Pine"
        )
        #expect(warning == ThemeStatusSummary(text: "VS Code: mvllow.rose-pine 未導入", level: .warning))

        let notchOnly = ThemeConfigEngine.summarizeApplyReports([], presetName: "Rosé Pine Dawn")
        #expect(notchOnly == ThemeStatusSummary(text: "Rosé Pine Dawn（ノッチのみ更新）", level: .success))
    }

    // MARK: - Applier Integration (Isolated Temp Dir)

    @Test("MacOSThemeTargetApplier が Ghostty / VS Code / Chrome へ正しく適用し Chrome ポリシーを解除できる")
    func applierUpdatesFilesAndRunsExpectedCommands() async throws {
        let fileManager = FileManager.default
        let tempHome = fileManager.temporaryDirectory
            .appendingPathComponent("minimal-notch-theme-test-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: tempHome) }

        let ghosttyDir = tempHome.appendingPathComponent(".config/ghostty")
        let vscodeDir = tempHome.appendingPathComponent("Library/Application Support/Code/User")
        let extensionsDir = tempHome.appendingPathComponent(".vscode/extensions/catppuccin.catppuccin-vsc-3.19.0")
        try fileManager.createDirectory(at: ghosttyDir, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: vscodeDir, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: extensionsDir, withIntermediateDirectories: true)

        let ghosttyConfig = ghosttyDir.appendingPathComponent("config")
        let vscodeSettings = vscodeDir.appendingPathComponent("settings.json")
        try "theme = Catppuccin Mocha\n".write(to: ghosttyConfig, atomically: true, encoding: .utf8)
        try "{\n    \"workbench.colorTheme\": \"Catppuccin Mocha\"\n}\n".write(
            to: vscodeSettings,
            atomically: true,
            encoding: .utf8
        )

        let recorded = RecordedCommands()
        let applier = MacOSThemeTargetApplier(
            homeDirectory: tempHome,
            runProcess: { executable, args in
                await recorded.record(executable, args)
                return ProcessExecutionResult(terminationStatus: 0)
            }
        )

        let reports = await applier.apply(
            preset: .catppuccinLatte,
            targets: [.ghostty, .vscode, .chrome]
        )

        #expect(reports == [
            ThemeTargetReport(target: .ghostty, outcome: .applied),
            ThemeTargetReport(target: .vscode, outcome: .applied),
            ThemeTargetReport(target: .chrome, outcome: .applied),
        ])

        let updatedGhostty = try String(contentsOf: ghosttyConfig, encoding: .utf8)
        #expect(updatedGhostty == "theme = Catppuccin Latte\n")

        let updatedVSCode = try String(contentsOf: vscodeSettings, encoding: .utf8)
        #expect(updatedVSCode.contains("\"workbench.colorTheme\": \"Catppuccin Latte\""))

        let calls = await recorded.calls
        #expect(calls.contains { $0.0 == "/usr/bin/pkill" && $0.1 == ["-USR2", "-x", "ghostty"] })
        #expect(calls.contains {
            $0.0 == "/usr/bin/defaults" &&
            $0.1 == ["write", "com.google.Chrome", "BrowserThemeColor", "-string", "#EFF1F5"]
        })
        #expect(calls.contains {
            $0.0 == "/usr/bin/open" &&
            $0.1 == ["-g", "-a", "Google Chrome", "--args", "--refresh-platform-policy", "--no-startup-window"]
        })

        // 未導入拡張（Rosé Pine）を選んだ場合は警告を返す
        let roseReports = await applier.apply(preset: .rosePine, targets: [.vscode])
        #expect(roseReports == [
            ThemeTargetReport(target: .vscode, outcome: .appliedWithWarning("VS Code: mvllow.rose-pine 未導入")),
        ])

        // Chrome ポリシー解除
        let resetOutcome = await applier.resetChromeThemePolicy()
        #expect(resetOutcome == .applied)
        let allCalls = await recorded.calls
        #expect(allCalls.contains {
            $0.0 == "/usr/bin/defaults" &&
            $0.1 == ["delete", "com.google.Chrome", "BrowserThemeColor"]
        })
    }

    // MARK: - Store

    @Test("ThemeSwitcherStore でテーマ選択するとパレット即時更新・設定永続化・非同期適用が動く")
    @MainActor
    func storeUpdatesAppearanceAndPersistsPreferences() async throws {
        let appearanceStore = NotchAppearanceStore()
        let mockApplier = MockThemeApplier(reports: [
            ThemeTargetReport(target: .ghostty, outcome: .applied),
            ThemeTargetReport(target: .vscode, outcome: .applied),
        ])
        var savedPreferences: ThemeSwitcherPreferences?

        let store = ThemeSwitcherStore(
            preferences: .default,
            applier: mockApplier,
            appearanceStore: appearanceStore,
            onPreferencesChanged: { savedPreferences = $0 }
        )

        #expect(store.enabledTargets == [.ghostty, .vscode])
        store.selectTheme(.rosePineMoon)

        #expect(store.selectedThemeID == ThemePreset.rosePineMoon.id)
        #expect(appearanceStore.palette == ThemePreset.rosePineMoon.notchPalette)
        #expect(savedPreferences == ThemeSwitcherPreferences(
            selectedThemeID: ThemePreset.rosePineMoon.id,
            enabledTargets: [.ghostty, .vscode]
        ))

        // 非同期の適用タスク完了を待つ
        for _ in 0..<20 where store.isApplying {
            try await Task.sleep(for: .milliseconds(10))
        }

        #expect(store.isApplying == false)
        #expect(store.statusSummary == ThemeStatusSummary(
            text: "Rosé Pine Moon → Ghostty・VS Code",
            level: .success
        ))
    }
}
