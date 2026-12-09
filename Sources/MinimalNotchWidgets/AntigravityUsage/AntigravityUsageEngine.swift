import Foundation

public enum AntigravityQuotaWindow: Equatable, Hashable, Sendable {
    case fiveHour
    case weekly
    case other(String)

    public var sortPriority: Int {
        switch self {
        case .fiveHour: 0
        case .weekly: 1
        case .other: 2
        }
    }
}

public struct AntigravityQuotaBucket: Equatable, Identifiable, Sendable {
    public let id: String
    public let window: AntigravityQuotaWindow
    public let remainingFraction: Double
    public let resetTime: Date?

    public init(
        id: String,
        window: AntigravityQuotaWindow,
        remainingFraction: Double,
        resetTime: Date? = nil
    ) {
        self.id = id
        self.window = window
        self.remainingFraction = min(1, max(0, remainingFraction.isFinite ? remainingFraction : 0))
        self.resetTime = resetTime
    }

    public var remainingPercent: Int {
        Int((remainingFraction * 100.0).rounded())
    }
}

public struct AntigravityModelGroup: Equatable, Identifiable, Sendable {
    public let id: String
    public let rawName: String
    public let displayName: String
    public let buckets: [AntigravityQuotaBucket]

    public init(
        id: String,
        rawName: String,
        displayName: String,
        buckets: [AntigravityQuotaBucket]
    ) {
        self.id = id
        self.rawName = rawName
        self.displayName = displayName
        self.buckets = buckets
    }
}

public struct AntigravityUsageSnapshot: Equatable, Sendable {
    public let groups: [AntigravityModelGroup]

    public init(groups: [AntigravityModelGroup]) {
        self.groups = groups
    }
}

public enum AntigravityUsageError: Error, Equatable, Sendable {
    case cliNotFound
    case commandFailed(String)
    case invalidPayload
    case timedOut

    public var userMessage: String {
        switch self {
        case .cliNotFound:
            return "agy CLI が見つかりません"
        case .commandFailed:
            return "使用状況の取得に失敗しました"
        case .invalidPayload:
            return "取得データの解析に失敗しました"
        case .timedOut:
            return "取得がタイムアウトしました"
        }
    }
}

public enum AntigravityUsageEngine {
    private struct CLIResponse: Decodable {
        let status: String?
        let command: CommandPayload?
    }

    private struct CommandPayload: Decodable {
        let name: String?
        let data: UsageData?
    }

    private struct UsageData: Decodable {
        let groups: [RawGroup]
    }

    private struct RawGroup: Decodable {
        let name: String
        let buckets: [RawBucket]
    }

    private struct RawBucket: Decodable {
        let id: String
        let window: String
        let remaining_fraction: Double
        let reset_time: String?
    }

    public static func parseUsageJSON(_ data: Data) throws -> AntigravityUsageSnapshot {
        let trimmedData: Data
        if let text = String(data: data, encoding: .utf8) {
            trimmedData = Data(text.trimmingCharacters(in: .whitespacesAndNewlines).utf8)
        } else {
            trimmedData = data
        }

        guard let decoded = try? JSONDecoder().decode(CLIResponse.self, from: trimmedData),
              let rawGroups = decoded.command?.data?.groups,
              !rawGroups.isEmpty
        else {
            throw AntigravityUsageError.invalidPayload
        }

        let groups = rawGroups.map { rawGroup -> AntigravityModelGroup in
            let buckets = rawGroup.buckets
                .map { rawBucket -> AntigravityQuotaBucket in
                    let window = quotaWindow(from: rawBucket.window)
                    let resetDate = rawBucket.reset_time.flatMap(parseISO8601Date)
                    return AntigravityQuotaBucket(
                        id: rawBucket.id,
                        window: window,
                        remainingFraction: rawBucket.remaining_fraction,
                        resetTime: resetDate
                    )
                }
                .sorted { lhs, rhs in
                    if lhs.window.sortPriority != rhs.window.sortPriority {
                        return lhs.window.sortPriority < rhs.window.sortPriority
                    }
                    return lhs.id < rhs.id
                }

            return AntigravityModelGroup(
                id: rawGroup.name,
                rawName: rawGroup.name,
                displayName: displayName(forGroupName: rawGroup.name),
                buckets: buckets
            )
        }

        return AntigravityUsageSnapshot(groups: groups)
    }

    public static func resolveExecutablePath(
        environment: [String: String],
        fileExists: (String) -> Bool
    ) -> String? {
        var candidates: [String] = []

        if let home = environment["HOME"], !home.isEmpty {
            candidates.append("\(home)/.local/bin/agy")
        }

        if let pathEnv = environment["PATH"], !pathEnv.isEmpty {
            for dir in pathEnv.split(separator: ":") where !dir.isEmpty {
                candidates.append("\(dir)/agy")
            }
        }

        candidates.append(contentsOf: [
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
        ])

        var seen = Set<String>()
        for candidate in candidates where seen.insert(candidate).inserted {
            if fileExists(candidate) {
                return candidate
            }
        }
        return nil
    }

    public static func quotaWindow(from rawValue: String) -> AntigravityQuotaWindow {
        switch rawValue.lowercased() {
        case "5h":
            return .fiveHour
        case "weekly":
            return .weekly
        default:
            return .other(rawValue)
        }
    }

    public static func displayName(forGroupName rawName: String) -> String {
        let lowercased = rawName.lowercased()
        if lowercased.contains("gemini") {
            return "Gemini"
        }
        if lowercased.contains("claude") || lowercased.contains("gpt") {
            return "Claude / GPT"
        }
        return rawName
    }

    public static func windowLabel(for window: AntigravityQuotaWindow) -> String {
        switch window {
        case .fiveHour: return "5時間"
        case .weekly: return "週間"
        case .other(let raw): return raw
        }
    }

    public static func windowIconName(for window: AntigravityQuotaWindow) -> String {
        switch window {
        case .fiveHour: return "clock"
        case .weekly: return "calendar"
        case .other: return "gauge.with.dots.needle.33percent"
        }
    }

    public static func severity(forRemainingFraction fraction: Double) -> MetricSeverity {
        let clamped = min(1, max(0, fraction.isFinite ? fraction : 0))
        if clamped <= 0.15 {
            return .high
        }
        if clamped <= 0.30 {
            return .elevated
        }
        return .normal
    }

    public static func formatPercent(_ fraction: Double) -> String {
        let clamped = min(1, max(0, fraction.isFinite ? fraction : 0))
        return "\(Int((clamped * 100.0).rounded()))%"
    }

    public static func formatResetCountdown(
        resetTime: Date?,
        now: Date,
        remainingFraction: Double
    ) -> String {
        guard let resetTime else {
            return remainingFraction >= 0.995 ? "フル残量" : "リセット未定"
        }

        let remainingSeconds = resetTime.timeIntervalSince(now)
        if remainingSeconds <= 60 {
            return "まもなく更新"
        }

        let totalMinutes = Int((remainingSeconds / 60.0).rounded())
        let days = totalMinutes / (24 * 60)
        let hours = (totalMinutes % (24 * 60)) / 60
        let minutes = totalMinutes % 60

        if days > 0 && hours > 0 {
            return "あと \(days)日\(hours)時間"
        }
        if days > 0 {
            return "あと \(days)日"
        }
        if hours > 0 && minutes > 0 {
            return "あと \(hours)時間\(minutes)分"
        }
        if hours > 0 {
            return "あと \(hours)時間"
        }
        return "あと \(minutes)分"
    }

    public static func formatUpdatedTime(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        return String(format: "%02d:%02d", hour, minute)
    }

    public static func parseISO8601Date(_ string: String) -> Date? {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: string) {
            return date
        }

        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: string)
    }
}
