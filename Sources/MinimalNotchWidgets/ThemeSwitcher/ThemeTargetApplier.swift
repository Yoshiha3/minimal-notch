import Darwin
import Foundation
import os

public protocol ThemeTargetApplying: Sendable {
    func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async
}

public typealias ProcessRunner = @Sendable (_ executablePath: String, _ arguments: [String]) async throws -> Void
public typealias ProcessAliveChecker = @Sendable (_ pid: Int32) -> Bool

public final class MacOSThemeTargetApplier: ThemeTargetApplying {
    private static let defaultProcessTimeout: Duration = .seconds(3)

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

    public func apply(preset: ThemePreset, targets: Set<ThemeTarget>) async {
        await withTaskGroup(of: Void.self) { group in
            for target in ThemeTarget.allCases where targets.contains(target) {
                group.addTask {
                    guard !Task.isCancelled else { return }
                    switch target {
                    case .ghostty:
                        await self.applyGhostty(preset: preset)
                    case .vscode:
                        self.applyVSCode(preset: preset)
                    case .neovim:
                        await self.applyNeovim(preset: preset)
                    case .macOSAppearance:
                        await self.applyMacOSAppearance(preset: preset)
                    }
                }
            }
        }
    }

    // MARK: - Ghostty

    private func applyGhostty(preset: ThemePreset) async {
        let configURL = resolveGhosttyConfigURL()
        let fileManager = FileManager.default
        guard (try? fileManager.createDirectory(
            at: configURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )) != nil else {
            return
        }

        let existing = (try? String(contentsOf: configURL, encoding: .utf8)) ?? ""
        let updated = ThemeConfigEngine.updateGhosttyConfig(existing, themeName: preset.ghosttyThemeName)
        guard (try? updated.write(to: configURL, atomically: true, encoding: .utf8)) != nil else {
            return
        }

        guard !Task.isCancelled else { return }
        _ = try? await runProcess("/usr/bin/pkill", ["-USR2", "-x", "ghostty"])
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

    private func applyVSCode(preset: ThemePreset) {
        let settingsURL = homeDirectory.appendingPathComponent("Library/Application Support/Code/User/settings.json")
        guard FileManager.default.fileExists(atPath: settingsURL.deletingLastPathComponent().path) else {
            return
        }

        let existing = (try? String(contentsOf: settingsURL, encoding: .utf8)) ?? ""
        let updated = ThemeConfigEngine.updateVSCodeSettings(
            existing,
            themeName: preset.vscodeThemeName,
            appearance: preset.appearance
        )
        try? updated.write(to: settingsURL, atomically: true, encoding: .utf8)
    }

    // MARK: - Neovim (LazyVim + 起動中インスタンスへライブ反映)

    private func applyNeovim(preset: ThemePreset) async {
        let fileManager = FileManager.default
        let pluginsDir = homeDirectory.appendingPathComponent(".config/nvim/lua/plugins")
        guard fileManager.fileExists(atPath: pluginsDir.path) else {
            return
        }

        let colorschemeFile = pluginsDir.appendingPathComponent("colorscheme.lua")
        let existing = (try? String(contentsOf: colorschemeFile, encoding: .utf8)) ?? ""
        guard let updated = ThemeConfigEngine.updateNeovimColorscheme(
            existing,
            colorschemeName: preset.neovimColorscheme,
            appearance: preset.appearance
        ) else {
            return
        }

        guard (try? updated.write(to: colorschemeFile, atomically: true, encoding: .utf8)) != nil else {
            return
        }

        guard !Task.isCancelled else { return }
        await reloadRunningNeovimInstances(preset: preset)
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
        await withTaskGroup(of: Void.self) { group in
            for socketPath in sockets {
                group.addTask {
                    guard !Task.isCancelled else { return }
                    _ = try? await self.runProcess(
                        nvimPath,
                        ["--server", socketPath, "--remote-expr", expression]
                    )
                }
            }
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

    private func applyMacOSAppearance(preset: ThemePreset) async {
        let script = ThemeConfigEngine.macOSAppearanceScript(for: preset.appearance)
        _ = try? await runProcess("/usr/bin/osascript", ["-e", script])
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
    ) async throws {
        try await runProcessWithTimeout(
            executablePath: executablePath,
            arguments: arguments,
            timeout: defaultProcessTimeout
        )
    }

    static func runProcessWithTimeout(
        executablePath: String,
        arguments: [String],
        timeout: Duration
    ) async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                try await spawnProcess(executablePath: executablePath, arguments: arguments)
            }
            group.addTask {
                try await Task.sleep(for: timeout)
                throw CancellationError()
            }

            defer { group.cancelAll() }
            try await group.next()
        }
    }

    private static func spawnProcess(
        executablePath: String,
        arguments: [String]
    ) async throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        struct ProcessState {
            var cancelled = false
            var resumed = false
        }
        let state = OSAllocatedUnfairLock(initialState: ProcessState())

        @Sendable func resumeOnce(_ action: () -> Void) {
            let shouldResume = state.withLock { current -> Bool in
                guard !current.resumed else { return false }
                current.resumed = true
                return true
            }
            if shouldResume {
                action()
            }
        }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                process.terminationHandler = { _ in
                    resumeOnce { continuation.resume() }
                }

                let alreadyCancelled = state.withLock { $0.cancelled }
                if alreadyCancelled || Task.isCancelled {
                    resumeOnce { continuation.resume(throwing: CancellationError()) }
                    return
                }

                do {
                    try process.run()
                } catch {
                    resumeOnce { continuation.resume(throwing: error) }
                    return
                }

                if state.withLock({ $0.cancelled }), process.isRunning {
                    process.terminate()
                }
            }
        } onCancel: {
            state.withLock { $0.cancelled = true }
            if process.isRunning {
                process.terminate()
            }
        }
    }
}
