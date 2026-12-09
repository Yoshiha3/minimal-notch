import Foundation

public protocol AntigravityUsageProviding: Sendable {
    func fetchUsage() async throws -> AntigravityUsageSnapshot
}

public final class CLIAGYUsageProvider: AntigravityUsageProviding {
    private let timeout: Duration

    public init(timeout: Duration = .seconds(45)) {
        self.timeout = timeout
    }

    public func fetchUsage() async throws -> AntigravityUsageSnapshot {
        let environment = Self.augmentedEnvironment()
        guard let executablePath = AntigravityUsageEngine.resolveExecutablePath(
            environment: environment,
            fileExists: { FileManager.default.isExecutableFile(atPath: $0) }
        ) else {
            throw AntigravityUsageError.cliNotFound
        }

        let outputData = try await runCLIWithTimeout(
            executablePath: executablePath,
            arguments: ["usage", "--json"],
            environment: environment,
            timeout: timeout
        )
        return try AntigravityUsageEngine.parseUsageJSON(outputData)
    }

    private static func augmentedEnvironment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        let home = env["HOME"] ?? NSHomeDirectory()
        env["HOME"] = home

        let existingPath = env["PATH"] ?? ""
        let extraPaths = [
            "\(home)/.local/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin",
            "/bin",
        ]
        var merged = existingPath.split(separator: ":").map(String.init)
        for path in extraPaths where !merged.contains(path) {
            merged.append(path)
        }
        env["PATH"] = merged.joined(separator: ":")
        return env
    }

    private func runCLIWithTimeout(
        executablePath: String,
        arguments: [String],
        environment: [String: String],
        timeout: Duration
    ) async throws -> Data {
        try await withThrowingTaskGroup(of: Data.self) { group in
            group.addTask {
                try await Self.runProcess(
                    executablePath: executablePath,
                    arguments: arguments,
                    environment: environment
                )
            }
            group.addTask {
                try await Task.sleep(for: timeout)
                throw AntigravityUsageError.timedOut
            }

            defer { group.cancelAll() }
            guard let result = try await group.next() else {
                throw AntigravityUsageError.commandFailed("No result")
            }
            return result
        }
    }

    private static func runProcess(
        executablePath: String,
        arguments: [String],
        environment: [String: String]
    ) async throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments
        process.environment = environment
        process.standardInput = FileHandle.nullDevice

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        return try await withTaskCancellationHandler {
            try await Task.detached(priority: .utility) {
                try process.run()

                // stdout/stderr を同時読み取りしてパイプバッファ詰まりを防ぐ
                let stderrTask = Task.detached(priority: .utility) {
                    stderrPipe.fileHandleForReading.readDataToEndOfFile()
                }
                let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let stderrData = await stderrTask.value

                process.waitUntilExit()

                guard process.terminationStatus == 0 else {
                    let stderrText = String(data: stderrData, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    throw AntigravityUsageError.commandFailed(stderrText)
                }

                return stdoutData
            }.value
        } onCancel: {
            if process.isRunning {
                process.terminate()
            }
        }
    }
}
