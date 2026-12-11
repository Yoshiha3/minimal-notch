import Darwin
import Foundation

public protocol ThemeTargetApplying: Sendable {
    func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async -> [ThemeTargetReport]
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
public typealias ProcessAliveChecker = @Sendable (_ pid: Int32) -> Bool

public final class MacOSThemeTargetApplier: ThemeTargetApplying {
    private let homeDirectory: URL
    private let socketSearchDirectories: [URL]
    private let environment: [String: String]
    private let runProcess: ProcessRunner
    private let isProcessAlive: ProcessAliveChecker
    private let isExecutableFile: @Sendable (String) -> Bool

    public init(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        socketSearchDirectories: [URL]? = nil,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        runProcess: @escaping ProcessRunner = MacOSThemeTargetApplier.defaultRunProcess,
        isProcessAlive: @escaping ProcessAliveChecker = MacOSThemeTargetApplier.defaultIsProcessAlive,
        isExecutableFile: @escaping @Sendable (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) {
        self.homeDirectory = homeDirectory
        self.socketSearchDirectories = socketSearchDirectories ?? Self.defaultNeovimSocketDirectories(environment: environment)
        self.environment = environment
        self.runProcess = runProcess
        self.isProcessAlive = isProcessAlive
        self.isExecutableFile = isExecutableFile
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
            case .neovim:
                outcome = await applyNeovim(preset: preset)
            case .macOSAppearance:
                outcome = await applyMacOSAppearance(preset: preset)
            }
            reports.append(ThemeTargetReport(target: target, outcome: outcome))
        }
        return reports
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

    // MARK: - Neovim (LazyVim + 起動中インスタンスへライブ反映)

    private func applyNeovim(preset: ThemePreset) async -> ThemeTargetOutcome {
        let fileManager = FileManager.default
        let nvimConfigDir = homeDirectory.appendingPathComponent(".config/nvim")
        guard fileManager.fileExists(atPath: nvimConfigDir.path) else {
            return .skipped("未導入")
        }

        let pluginsDir = nvimConfigDir.appendingPathComponent("lua/plugins")
        let colorschemeFile = pluginsDir.appendingPathComponent("colorscheme.lua")

        guard fileManager.fileExists(atPath: pluginsDir.path) else {
            return .skipped("lua/plugins なし")
        }

        do {
            let existing = (try? String(contentsOf: colorschemeFile, encoding: .utf8)) ?? ""
            guard let updated = ThemeConfigEngine.updateNeovimColorscheme(
                existing,
                colorschemeName: preset.neovimColorscheme,
                appearance: preset.appearance
            ) else {
                return .skipped("colorscheme未定義")
            }
            try updated.write(to: colorschemeFile, atomically: true, encoding: .utf8)

            // 起動中の全 Neovim インスタンスへ RPC 経由でリアルタイム反映する
            await reloadRunningNeovimInstances(preset: preset)

            if !hasNeovimPlugin(name: preset.neovimPluginName) {
                return .appliedWithWarning("Neovim: \(preset.neovimPluginName) 未導入")
            }
            return .applied
        } catch {
            return .failed("設定書込失敗")
        }
    }

    private func reloadRunningNeovimInstances(preset: ThemePreset) async {
        guard let nvimPath = ThemeConfigEngine.resolveNeovimExecutablePath(
            environment: environment,
            fileExists: isExecutableFile
        ) else {
            return
        }

        let expression = ThemeConfigEngine.neovimLiveReloadExpression(
            colorschemeName: preset.neovimColorscheme,
            appearance: preset.appearance
        )
        let sockets = discoverActiveNeovimSockets()
        for socketPath in sockets {
            _ = try? await runProcess(
                nvimPath,
                ["--server", socketPath, "--remote-expr", expression]
            )
        }
    }

    private func discoverActiveNeovimSockets() -> [String] {
        let fileManager = FileManager.default
        var sockets: [String] = []
        var seen = Set<String>()

        for rootDir in socketSearchDirectories {
            guard fileManager.fileExists(atPath: rootDir.path),
                  let enumerator = fileManager.enumerator(
                      at: rootDir,
                      includingPropertiesForKeys: nil,
                      options: [.skipsHiddenFiles]
                  ) else {
                continue
            }

            while let url = enumerator.nextObject() as? URL {
                let fileName = url.lastPathComponent
                let resolvedPath = url.resolvingSymlinksInPath().path
                guard let pid = ThemeConfigEngine.parseNeovimSocketPID(fileName: fileName),
                      isProcessAlive(pid),
                      seen.insert(resolvedPath).inserted else {
                    continue
                }
                sockets.append(resolvedPath)
            }
        }

        return sockets.sorted()
    }

    private func hasNeovimPlugin(name: String) -> Bool {
        let fileManager = FileManager.default
        let lazyDir = homeDirectory.appendingPathComponent(".local/share/nvim/lazy")
        if let entries = try? fileManager.contentsOfDirectory(atPath: lazyDir.path) {
            let needle = name.lowercased()
            if entries.contains(where: { $0.lowercased().contains(needle) }) {
                return true
            }
        }

        let lockFile = homeDirectory.appendingPathComponent(".config/nvim/lazy-lock.json")
        if let content = try? String(contentsOf: lockFile, encoding: .utf8) {
            return content.lowercased().contains("\"\(name.lowercased())")
        }
        return false
    }

    private static func defaultNeovimSocketDirectories(environment: [String: String]) -> [URL] {
        let user = NSUserName()
        var dirs: [URL] = []
        if let xdgRuntime = environment["XDG_RUNTIME_DIR"], !xdgRuntime.isEmpty {
            dirs.append(URL(fileURLWithPath: xdgRuntime))
        }
        dirs.append(URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("nvim.\(user)"))
        dirs.append(URL(fileURLWithPath: "/tmp/nvim.\(user)"))
        return dirs
    }

    // MARK: - macOS 外観（ライト / ダーク追従）

    private func applyMacOSAppearance(preset: ThemePreset) async -> ThemeTargetOutcome {
        let script = ThemeConfigEngine.macOSAppearanceScript(for: preset.appearance)
        do {
            let result = try await runProcess("/usr/bin/osascript", ["-e", script])
            return result.terminationStatus == 0 ? .applied : .failed("OS外観切替失敗")
        } catch {
            return .failed("OS外観切替エラー")
        }
    }

    // MARK: - Process Helpers

    public static func defaultIsProcessAlive(_ pid: Int32) -> Bool {
        guard pid > 0 else { return false }
        if Darwin.kill(pid, 0) == 0 {
            return true
        }
        return errno == EPERM
    }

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
