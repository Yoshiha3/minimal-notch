import Foundation

public protocol ThemeTargetApplying: Sendable {
    func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async -> [ThemeTargetReport]
    func resetChromeThemePolicy() async -> ThemeTargetOutcome
}

public struct ProcessExecutionResult: Sendable, Equatable {
    public let terminationStatus: Int32
    public let stderr: String

    public init(terminationStatus: Int32, stderr: String = "") {
        self.terminationStatus = terminationStatus
        self.stderr = stderr
    }
}

public typealias ProcessRunner = @Sendable (_ executablePath: String, _ arguments: [String]) async throws -> ProcessExecutionResult

public final class MacOSThemeTargetApplier: ThemeTargetApplying {
    private let homeDirectory: URL
    private let runProcess: ProcessRunner

    public init(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        runProcess: @escaping ProcessRunner = MacOSThemeTargetApplier.defaultRunProcess
    ) {
        self.homeDirectory = homeDirectory
        self.runProcess = runProcess
    }

    public func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async -> [ThemeTargetReport] {
        var reports: [ThemeTargetReport] = []
        for target in ThemeTarget.allCases where targets.contains(target) {
            let outcome: ThemeTargetOutcome
            switch target {
            case .ghostty:
                outcome = await applyGhostty(preset: preset)
            case .vscode:
                outcome = applyVSCode(preset: preset)
            case .chrome:
                outcome = await applyChrome(preset: preset)
            }
            reports.append(ThemeTargetReport(target: target, outcome: outcome))
        }
        return reports
    }

    public func resetChromeThemePolicy() async -> ThemeTargetOutcome {
        do {
            let deleteResult = try await runProcess(
                "/usr/bin/defaults",
                ["delete", "com.google.Chrome", "BrowserThemeColor"]
            )
            // キー未設定時は非ゼロだが「すでに解除済み」としてそのまま進める
            if deleteResult.terminationStatus != 0 && !deleteResult.stderr.localizedCaseInsensitiveContains("does not exist") {
                return .failed("ポリシー削除失敗")
            }
            await refreshChromePolicyIfRunning()
            return .applied
        } catch {
            return .failed("ポリシー削除エラー")
        }
    }

    // MARK: - Ghostty

    private func applyGhostty(preset: ThemePreset) async -> ThemeTargetOutcome {
        let configURL = resolveGhosttyConfigURL()
        do {
            let fileManager = FileManager.default
            try fileManager.createDirectory(
                at: configURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let existing = (try? String(contentsOf: configURL, encoding: .utf8)) ?? ""
            let updated = ThemeConfigEngine.updateGhosttyConfig(existing, themeName: preset.ghosttyThemeName)
            try updated.write(to: configURL, atomically: true, encoding: .utf8)

            // 起動中 Ghostty へ設定リロードシグナルを送る（未起動なら非ゼロになるが無視）
            _ = try? await runProcess("/usr/bin/pkill", ["-USR2", "-x", "ghostty"])
            return .applied
        } catch {
            return .failed("設定書込失敗")
        }
    }

    private func resolveGhosttyConfigURL() -> URL {
        let fileManager = FileManager.default
        let xdgConfig = homeDirectory.appendingPathComponent(".config/ghostty/config")
        if fileManager.fileExists(atPath: xdgConfig.path) {
            return xdgConfig
        }
        let appSupportDir = homeDirectory.appendingPathComponent("Library/Application Support/com.mitchellh.ghostty")
        let appSupportConfig = appSupportDir.appendingPathComponent("config")
        if fileManager.fileExists(atPath: appSupportConfig.path) {
            return appSupportConfig
        }
        let appSupportGhostty = appSupportDir.appendingPathComponent("config.ghostty")
        if fileManager.fileExists(atPath: appSupportGhostty.path) {
            return appSupportGhostty
        }
        return xdgConfig
    }

    // MARK: - VS Code

    private func applyVSCode(preset: ThemePreset) -> ThemeTargetOutcome {
        let settingsURL = homeDirectory.appendingPathComponent("Library/Application Support/Code/User/settings.json")
        let fileManager = FileManager.default
        let parentDir = settingsURL.deletingLastPathComponent()

        guard fileManager.fileExists(atPath: parentDir.path) else {
            return .skipped("未導入")
        }

        do {
            let existing = (try? String(contentsOf: settingsURL, encoding: .utf8)) ?? ""
            let updated = ThemeConfigEngine.updateVSCodeSettings(
                existing,
                themeName: preset.vscodeThemeName,
                appearance: preset.appearance
            )
            try updated.write(to: settingsURL, atomically: true, encoding: .utf8)

            if !hasVSCodeExtension(idPrefix: preset.vscodeExtensionID) {
                return .appliedWithWarning("VS Code: \(preset.vscodeExtensionID) 未導入")
            }
            return .applied
        } catch {
            return .failed("設定書込失敗")
        }
    }

    private func hasVSCodeExtension(idPrefix: String) -> Bool {
        let extensionsDir = homeDirectory.appendingPathComponent(".vscode/extensions")
        guard let entries = try? FileManager.default.contentsOfDirectory(atPath: extensionsDir.path) else {
            return false
        }
        let needle = idPrefix.lowercased()
        return entries.contains { $0.lowercased().hasPrefix(needle) }
    }

    // MARK: - Google Chrome (試用)

    private func applyChrome(preset: ThemePreset) async -> ThemeTargetOutcome {
        do {
            let writeResult = try await runProcess(
                "/usr/bin/defaults",
                ["write", "com.google.Chrome", "BrowserThemeColor", "-string", preset.chromeThemeHex]
            )
            guard writeResult.terminationStatus == 0 else {
                return .failed("defaults書込失敗")
            }

            let refreshed = await refreshChromePolicyIfRunning()
            if refreshed {
                return .applied
            }
            return .appliedWithWarning("Chrome: 再起動後に反映")
        } catch {
            return .failed("適用エラー")
        }
    }

    @discardableResult
    private func refreshChromePolicyIfRunning() async -> Bool {
        guard let pgrep = try? await runProcess("/usr/bin/pgrep", ["-x", "Google Chrome"]),
              pgrep.terminationStatus == 0 else {
            return false
        }
        let result = try? await runProcess(
            "/usr/bin/open",
            ["-g", "-a", "Google Chrome", "--args", "--refresh-platform-policy", "--no-startup-window"]
        )
        return result?.terminationStatus == 0
    }

    // MARK: - Process Helper

    public static func defaultRunProcess(
        executablePath: String,
        arguments: [String]
    ) async throws -> ProcessExecutionResult {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let stderrPipe = Pipe()
            process.executableURL = URL(fileURLWithPath: executablePath)
            process.arguments = arguments
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            process.standardError = stderrPipe

            process.terminationHandler = { terminated in
                let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                let stderr = String(data: data, encoding: .utf8) ?? ""
                continuation.resume(
                    returning: ProcessExecutionResult(
                        terminationStatus: terminated.terminationStatus,
                        stderr: stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                )
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}
