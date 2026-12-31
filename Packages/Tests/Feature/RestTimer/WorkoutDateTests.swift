import Domain
import Foundation
@testable import RestTimerFeatureImpl
import Testing

struct WorkoutDateTests {
    @Test
    func 한국_자정을_넘겨도_시작한_날에만_표시한다() throws {
        let before = try Date("2026-12-30T14:30:00Z", strategy: .iso8601)
        let after = try Date("2026-12-30T15:00:00Z", strategy: .iso8601)
        let rest = RestRecord(startedAt: after, seconds: 30)
        let record = WorkoutRecord(id: UUID(), name: "상체", endedAt: after.addingTimeInterval(3600),
                                   rests: [rest], startedAt: before)
        let legacy = WorkoutRecord(id: UUID(), name: "하체", endedAt: after,
                                   rests: [RestRecord(startedAt: before, seconds: 30)])
        let history = [record, legacy]
        #expect(WorkoutDate.records(history, on: nil) == history)
        #expect(WorkoutDate.records(history, on: before) == history)
        #expect(WorkoutDate.records(history, on: after).isEmpty)
        #expect(before.formatted(WorkoutDate.dateTime).contains("12월 30일"))
        #expect(before.formatted(WorkoutDate.time).contains("오후"))
    }
}
