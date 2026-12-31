@testable import Data
import Domain
import Foundation
import Testing

struct WorkoutJournalClientTests {
    @Test
    func 시간_목록이_없는_이전_기록을_읽을_수_있다() throws {
        let json = #"{"fixedSeconds":37,"rests":[],"history":[]}"#
        let journal = try JSONDecoder().decode(WorkoutJournal.self, from: Data(json.utf8))
        #expect(journal.fixedSeconds == 37)
        #expect(journal.presetSeconds == nil)
        #expect(journal.workoutStartedAt == nil)
    }

    @Test
    func 시작_시각과_메모가_없는_기록도_보존된다() throws {
        let json = """
        {"fixedSeconds":90,"presetSeconds":[20,60,90,120,150,180,210],"rests":[],"history":[
          {"id":"00000000-0000-0000-0000-000000000001","name":"상체","endedAt":120,
           "rests":[{"startedAt":60,"seconds":30}]}
        ]}
        """
        let journal = try JSONDecoder().decode(WorkoutJournal.self, from: Data(json.utf8))
        let record = try #require(journal.history.first)
        #expect(record.startedAt == nil)
        #expect(record.memo == nil)
        #expect(record.rests.first?.seconds == 30)
        let data = try JSONEncoder().encode(journal)
        #expect(try JSONDecoder().decode(WorkoutJournal.self, from: data) == journal)
    }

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
        journal.presetSeconds = [15, 60, 90, 120, 150, 180, 210]
        journal.workoutStartedAt = start.addingTimeInterval(-60)
        journal.restingSince = start
        journal.rests = [RestRecord(startedAt: start.addingTimeInterval(-60), seconds: 30)]
        journal.history = [WorkoutRecord(id: UUID(), name: "하체", endedAt: start, rests: journal.rests,
                                         startedAt: journal.workoutStartedAt, memo: "스쿼트\n다음엔 5kg 추가")]
        try client.save(journal)

        let restored = WorkoutJournalClient.local { UserDefaults(suiteName: suite) ?? UserDefaults() }
        #expect(try restored.load() == journal)
    }
}
