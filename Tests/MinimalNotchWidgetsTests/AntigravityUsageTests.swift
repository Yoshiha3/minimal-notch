import Foundation
import Testing
@testable import MinimalNotchWidgets

private actor MockUsageProvider: AntigravityUsageProviding {
    private var results: [Result<AntigravityUsageSnapshot, Error>]
    private var index = 0

    init(results: [Result<AntigravityUsageSnapshot, Error>]) {
        self.results = results
    }

    func fetchUsage() async throws -> AntigravityUsageSnapshot {
        let current = results[min(index, results.count - 1)]
        index += 1
        return try current.get()
    }
}

@Suite("AntigravityUsageEngine")
struct AntigravityUsageTests {
    @Test("agy usage --json のレスポンスを解析し5時間枠を先頭に並べる")
    func parsesCLIUsageJSONAndSortsBuckets() throws {
        let json = """
        {
          "conversation_id": "",
          "status": "SUCCESS",
          "command": {
            "name": "usage",
            "data": {
              "groups": [
                {
                  "name": "Gemini Models",
                  "buckets": [
                    {
                      "id": "gemini-weekly",
                      "name": "Weekly Limit Remaining",
                      "window": "weekly",
                      "remaining_fraction": 0.7727855443954468,
                      "reset_time": "2026-12-13T00:33:56Z"
                    },
                    {
                      "id": "gemini-5h",
                      "name": "Five Hour Limit Remaining",
                      "window": "5h",
                      "remaining_fraction": 0.8259931206703186,
                      "reset_time": "2026-12-09T05:43:35Z"
                    }
                  ]
                },
                {
                  "name": "Claude and GPT models",
                  "buckets": [
                    {
                      "id": "3p-weekly",
                      "name": "Weekly Limit Remaining",
                      "window": "weekly",
                      "remaining_fraction": 1
                    },
                    {
                      "id": "3p-5h",
                      "name": "Five Hour Limit Remaining",
                      "window": "5h",
                      "remaining_fraction": 1
                    }
                  ]
                }
              ]
            }
          }
        }
        """

        let snapshot = try AntigravityUsageEngine.parseUsageJSON(Data(json.utf8))
        #expect(snapshot.groups.count == 2)

        let gemini = snapshot.groups[0]
        #expect(gemini.displayName == "Gemini")
        #expect(gemini.buckets.count == 2)
        #expect(gemini.buckets[0].window == .fiveHour)
        #expect(gemini.buckets[0].remainingPercent == 83)
        #expect(gemini.buckets[0].resetTime != nil)
        #expect(gemini.buckets[1].window == .weekly)
        #expect(gemini.buckets[1].remainingPercent == 77)
        #expect(gemini.buckets[1].resetTime != nil)

        let claude = snapshot.groups[1]
        #expect(claude.displayName == "Claude / GPT")
        #expect(claude.buckets[0].window == .fiveHour)
        #expect(claude.buckets[0].remainingPercent == 100)
        #expect(claude.buckets[0].resetTime == nil)
        #expect(claude.buckets[1].window == .weekly)
    }

    @Test("不正なJSONまたは空グループはinvalidPayloadエラーになる")
    func rejectsMalformedUsageJSON() {
        #expect(throws: AntigravityUsageError.invalidPayload) {
            try AntigravityUsageEngine.parseUsageJSON(Data("not json".utf8))
        }

        let emptyGroups = #"{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[]}}}"#
        #expect(throws: AntigravityUsageError.invalidPayload) {
            try AntigravityUsageEngine.parseUsageJSON(Data(emptyGroups.utf8))
        }
    }

    @Test("agy実行ファイルパスをHOME・PATH・標準配置先から順に解決する")
    func resolvesExecutablePathInPriorityOrder() {
        let env = [
            "HOME": "/Users/tester",
            "PATH": "/usr/bin:/custom/bin",
        ]

        let fromLocalBin = AntigravityUsageEngine.resolveExecutablePath(
            environment: env,
            fileExists: { $0 == "/Users/tester/.local/bin/agy" || $0 == "/custom/bin/agy" }
        )
        #expect(fromLocalBin == "/Users/tester/.local/bin/agy")

        let fromCustomPath = AntigravityUsageEngine.resolveExecutablePath(
            environment: env,
            fileExists: { $0 == "/custom/bin/agy" }
        )
        #expect(fromCustomPath == "/custom/bin/agy")

        let fromHomebrew = AntigravityUsageEngine.resolveExecutablePath(
            environment: [:],
            fileExists: { $0 == "/opt/homebrew/bin/agy" }
        )
        #expect(fromHomebrew == "/opt/homebrew/bin/agy")

        let missing = AntigravityUsageEngine.resolveExecutablePath(
            environment: env,
            fileExists: { _ in false }
        )
        #expect(missing == nil)
    }

    @Test("リセットまでの残り時間と残量重要度を正しくフォーマット・判定する")
    func formatsResetCountdownAndSeverity() throws {
        let now = try #require(AntigravityUsageEngine.parseISO8601Date("2026-12-09T02:31:00Z"))
        let in3d22h = try #require(AntigravityUsageEngine.parseISO8601Date("2026-12-13T00:31:00Z"))
        let in3h12m = try #require(AntigravityUsageEngine.parseISO8601Date("2026-12-09T05:43:00Z"))
        let in45m = try #require(AntigravityUsageEngine.parseISO8601Date("2026-12-09T03:16:00Z"))
        let in20s = try #require(AntigravityUsageEngine.parseISO8601Date("2026-12-09T02:31:20Z"))

        #expect(
            AntigravityUsageEngine.formatResetCountdown(resetTime: in3d22h, now: now, remainingFraction: 0.77)
                == "あと 3日22時間"
        )
        #expect(
            AntigravityUsageEngine.formatResetCountdown(resetTime: in3h12m, now: now, remainingFraction: 0.83)
                == "あと 3時間12分"
        )
        #expect(
            AntigravityUsageEngine.formatResetCountdown(resetTime: in45m, now: now, remainingFraction: 0.40)
                == "あと 45分"
        )
        #expect(
            AntigravityUsageEngine.formatResetCountdown(resetTime: in20s, now: now, remainingFraction: 0.10)
                == "まもなく更新"
        )
        #expect(
            AntigravityUsageEngine.formatResetCountdown(resetTime: nil, now: now, remainingFraction: 1.0)
                == "フル残量"
        )
        #expect(
            AntigravityUsageEngine.formatResetCountdown(resetTime: nil, now: now, remainingFraction: 0.5)
                == "リセット未定"
        )

        #expect(AntigravityUsageEngine.severity(forRemainingFraction: 0.80) == .normal)
        #expect(AntigravityUsageEngine.severity(forRemainingFraction: 0.25) == .elevated)
        #expect(AntigravityUsageEngine.severity(forRemainingFraction: 0.10) == .high)
    }

    @Test("AntigravityUsageStoreは取得成功時に更新し失敗時は前回のスナップショットを保持する")
    @MainActor
    func storeUpdatesAndRetainsSnapshotOnTransientFailure() async throws {
        let fixedNow = try #require(AntigravityUsageEngine.parseISO8601Date("2026-12-09T02:31:00Z"))
        let expectedSnapshot = AntigravityUsageSnapshot(groups: [
            AntigravityModelGroup(
                id: "Gemini Models",
                rawName: "Gemini Models",
                displayName: "Gemini",
                buckets: [
                    AntigravityQuotaBucket(id: "gemini-5h", window: .fiveHour, remainingFraction: 0.83),
                    AntigravityQuotaBucket(id: "gemini-weekly", window: .weekly, remainingFraction: 0.77),
                ]
            ),
        ])

        let provider = MockUsageProvider(results: [
            .success(expectedSnapshot),
            .failure(AntigravityUsageError.timedOut),
        ])

        let store = AntigravityUsageStore(
            provider: provider,
            nowProvider: { fixedNow },
            autoStart: false
        )

        await store.refreshNow()
        #expect(store.snapshot == expectedSnapshot)
        #expect(store.lastUpdatedAt == fixedNow)
        #expect(store.errorMessage == nil)
        #expect(store.isRefreshing == false)

        await store.refreshNow()
        #expect(store.snapshot == expectedSnapshot)
        #expect(store.errorMessage == AntigravityUsageError.timedOut.userMessage)
        #expect(store.isRefreshing == false)
    }
}
