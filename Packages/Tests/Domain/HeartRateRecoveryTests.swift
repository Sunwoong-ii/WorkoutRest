import Domain
import Foundation
import Testing

struct HeartRateRecoveryTests {
    private let start = Date(timeIntervalSince1970: 0)

    @Test
    func 기록한_샘플로_최고와_현재_심박수를_구한다() {
        // Given
        var recovery = HeartRateRecovery(targetBPM: 115)

        // When
        recovery.record(HeartRateSample(bpm: 150, date: start))
        recovery.record(HeartRateSample(bpm: 156, date: start.addingTimeInterval(10)))
        recovery.record(HeartRateSample(bpm: 128, date: start.addingTimeInterval(60)))

        // Then
        #expect(recovery.peakBPM == 156)
        #expect(recovery.currentBPM == 128)
    }

    @Test
    func 현재_심박수가_목표보다_높으면_차이는_음수이고_회복_전이다() {
        // Given
        var recovery = HeartRateRecovery(targetBPM: 115)

        // When
        recovery.record(HeartRateSample(bpm: 128, date: start))

        // Then
        #expect(recovery.bpmToTarget == -13)
        #expect(recovery.isRecovered == false)
    }

    @Test
    func 현재_심박수가_목표와_같으면_회복된_것이다() {
        // Given
        var recovery = HeartRateRecovery(targetBPM: 115)

        // When
        recovery.record(HeartRateSample(bpm: 115, date: start))

        // Then
        #expect(recovery.bpmToTarget == 0)
        #expect(recovery.isRecovered)
    }

    @Test
    func 샘플이_없으면_회복_전이고_값이_없다() {
        // Given / When
        let recovery = HeartRateRecovery(targetBPM: 115)

        // Then
        #expect(recovery.peakBPM == nil)
        #expect(recovery.currentBPM == nil)
        #expect(recovery.bpmToTarget == nil)
        #expect(recovery.isRecovered == false)
    }
}
