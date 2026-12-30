@testable import Data
import Domain
import Foundation
import Testing

struct WorkoutJournalClientTests {
    @Test
    func 새_클라이언트로_진행_중인_휴식과_이전_운동을_다시_읽는다() throws {
        let suite = "WorkoutJournalTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let client = WorkoutJournalClient.local { UserDefaults(suiteName: suite) ?? UserDefaults() }
        #expect(try client.load() == WorkoutJournal())
        let start = Date(timeIntervalSince1970: 1_000)
        var journal = WorkoutJournal()
        journal.fixedSeconds = 45
        journal.restingSince = start
        journal.rests = [RestRecord(startedAt: start.addingTimeInterval(-60), seconds: 30)]
        journal.history = [WorkoutRecord(id: UUID(), name: "하체", endedAt: start, rests: journal.rests)]
        try client.save(journal)

        let restored = WorkoutJournalClient.local { UserDefaults(suiteName: suite) ?? UserDefaults() }
        #expect(try restored.load() == journal)
    }
}
