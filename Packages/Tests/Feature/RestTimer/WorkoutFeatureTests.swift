import ComposableArchitecture
import Domain
import Foundation
@testable import RestTimerFeatureImpl
import Testing

@MainActor
struct WorkoutFeatureTests {
    private let start = Date(timeIntervalSince1970: 1_000)

    @Test
    func 세트_유형은_웜업_본세트_미구분_순서로_순환한다() {
        #expect(WorkoutSetType.warmup.next == .working)
        #expect(WorkoutSetType.working.next == .unclassified)
        #expect(WorkoutSetType.unclassified.next == .warmup)
    }

    @Test
    func 이전_기록과_직접_선택한_미구분을_함께_집계한다() throws {
        let types: [WorkoutSetType?] = [.working, .warmup, .working, nil, .unclassified]
        let record = WorkoutRecord(
            id: UUID(), name: "운동", endedAt: start,
            rests: types.map { RestRecord(startedAt: start, seconds: 30, setType: $0) }
        )
        let restored = try JSONDecoder().decode(WorkoutRecord.self, from: JSONEncoder().encode(record))
        #expect(restored.setCounts == [.working: 2, .warmup: 1, .unclassified: 2])
        #expect(restored.setCounts.values.reduce(0, +) == record.rests.count)
    }

    @Test
    func 휴식_만료_직후_전환하면_이전_세트는_웜업으로_남는다() async {
        var state = WorkoutFeature.State()
        state.timer.status = .resting(startedAt: start)
        state.journal.workoutStartedAt = start
        state.journal.restingSince = start
        let saved = LockIsolated(WorkoutJournal())
        let store = TestStore(initialState: state) {
            WorkoutFeature()
        } withDependencies: {
            $0.date = .constant(self.start.addingTimeInterval(90))
            $0.workoutJournal.save = { saved.setValue($0) }
        }
        let change = WorkoutFeature.Action.selectSetType(.working, setNumber: 2)
        await store.send(.selectSetType(.working, setNumber: 1))
        await store.send(change)
        await store.receive(.timer(.tick)) {
            $0.timer.elapsed = .seconds(90)
            $0.timer.status = .finished
            $0.timer.setNumber = 2
            $0.journal.restingSince = nil
            $0.journal.rests = [RestRecord(startedAt: self.start, seconds: 90, setType: .warmup)]
        }
        await store.receive(change) { $0.journal.selectedSetType = .working }
        await store.send(.selectSetType(.warmup, setNumber: 1))
        await store.send(change)
        #expect(saved.value.currentSetType == .working)
        await store.send(.discardWorkout) {
            $0.clearWorkout()
        }
        #expect(saved.value.currentSetType == .warmup)
    }

    @Test
    func 기존_세트에는_유형을_임의로_붙이지_않는다() throws {
        let data = Data(#"{"startedAt":123,"seconds":30}"#.utf8)
        let record = try JSONDecoder().decode(RestRecord.self, from: data)
        #expect(record.setType == nil)
    }

    @Test
    func 잠금화면에서_30초를_90초로_재설정하면_기존_알림부터_해제한다() async {
        var state = WorkoutFeature.State()
        state.timer.fixedDuration = .seconds(30)
        state.timer.status = .resting(startedAt: start)
        state.journal.fixedSeconds = 30
        state.journal.restingSince = start
        state.journal.workoutStartedAt = start
        let now = LockIsolated(start.addingTimeInterval(10))
        let pending = LockIsolated<Duration?>(.seconds(20))
        let store = TestStore(initialState: state) {
            WorkoutFeature()
        } withDependencies: {
            $0.date = DateGenerator { now.value }
            $0.workoutJournal.save = { _ in }
            $0.restNotification.cancelRestEnd = { pending.setValue(nil) }
            $0.restNotification.requestAuthorization = {
                #expect(pending.value == nil)
                return true
            }
            $0.restNotification.scheduleRestEnd = { pending.setValue($0) }
        }
        await store.send(.selectSetType(.working, setNumber: 1)) {
            $0.journal.selectedSetType = .working
        }
        #expect(pending.value == .seconds(20))
        await store.send(.timer(.lockScreenPreset(.seconds(90)))) {
            $0.timer.fixedDuration = .seconds(90)
            $0.timer.status = .resting(startedAt: now.value)
            $0.timer.recoverySetNumber = 1
            $0.timer.recovery = HeartRateRecovery(targetBPM: 115)
            $0.journal.fixedSeconds = 90
            $0.journal.originalRestStart = self.start
            $0.journal.restingSince = now.value
        }
        await store.finish()
        #expect(pending.value == .seconds(90))
        #expect(store.state.journal.currentSetType == .working)
        now.setValue(start.addingTimeInterval(30))
        await store.send(.timer(.tick)) { $0.timer.elapsed = .seconds(20) }
        #expect(store.state.timer.remaining == .seconds(70))
        #expect(store.state.timer.setNumber == 1)
    }

    @Test
    func 잠금화면에서_같은_시간을_다시_누르면_휴식만_처음부터_잰다() async {
        var state = WorkoutFeature.State()
        state.journal.workoutStartedAt = start
        state.journal.restingSince = start
        state.timer.status = .resting(startedAt: start)
        state.timer.elapsed = .seconds(20)
        let now = LockIsolated(start.addingTimeInterval(20))
        let saved = LockIsolated(WorkoutJournal())
        let store = TestStore(initialState: state) {
            WorkoutFeature()
        } withDependencies: {
            $0.date = DateGenerator { now.value }
            $0.restNotification.requestAuthorization = { false }
            $0.restNotification.cancelRestEnd = {}
            $0.workoutJournal.save = { saved.setValue($0) }
        }
        await store.send(.timer(.lockScreenPreset(.seconds(90)))) {
            $0.timer.status = .resting(startedAt: now.value)
            $0.timer.elapsed = .zero
            $0.timer.recoverySetNumber = 1
            $0.timer.recovery = HeartRateRecovery(targetBPM: 115)
            $0.journal.originalRestStart = self.start
            $0.journal.restingSince = now.value
        }
        #expect(saved.value == store.state.journal)
        now.setValue(start.addingTimeInterval(35))
        await store.send(.timer(.tick)) { $0.timer.elapsed = .seconds(15) }
        await store.send(.selectSetType(.working, setNumber: 1)) {
            $0.journal.selectedSetType = .working
        }
        #expect(saved.value.currentSetType == .working)
        #expect(store.state.timer.remaining == .seconds(75))
        now.setValue(start.addingTimeInterval(110))
        await store.send(.timer(.tick)) {
            $0.timer.elapsed = .seconds(90)
            $0.timer.status = .finished
            $0.timer.setNumber = 2
            $0.journal.restingSince = nil
            $0.journal.originalRestStart = nil
            $0.journal.rests = [RestRecord(startedAt: self.start, seconds: 110, setType: .working)]
        }
    }

    @Test
    func 첫_휴식_취소와_재실행_후에도_처음_시각부터_저장하고_조회한다() async throws {
        let initial = try Date("2026-12-30T14:59:30Z", strategy: .iso8601)
        let next = initial.addingTimeInterval(60)
        let now = LockIsolated(initial)
        let saved = LockIsolated(WorkoutJournal())
        let clock = TestClock()
        let id = UUID()
        let store = TestStore(initialState: WorkoutFeature.State()) {
            WorkoutFeature()
        } withDependencies: {
            $0.date = DateGenerator { now.value }
            $0.continuousClock = clock
            $0.workoutJournal.save = { saved.setValue($0) }
            $0.restNotification.cancelRestEnd = {}
            $0.restNotification.requestAuthorization = { false }
        }
        await store.send(.timer(.presetTapped(.seconds(90)))) {
            $0.timer.status = .resting(startedAt: initial)
            $0.timer.recovery = HeartRateRecovery(targetBPM: 115)
            $0.timer.recoverySetNumber = 1
            $0.journal.workoutStartedAt = initial
            $0.journal.restingSince = initial
        }
        await store.send(.timer(.stopButtonTapped)) {
            $0.timer.status = .waiting
            $0.journal.restingSince = nil
        }
        await store.finish()
        now.setValue(next)
        let restored = TestStore(initialState: WorkoutFeature.State()) {
            WorkoutFeature()
        } withDependencies: {
            $0.workoutJournal.load = { saved.value }
            $0.workoutJournal.save = { saved.setValue($0) }
            $0.date = DateGenerator { now.value }
            $0.uuid = .constant(id)
            $0.continuousClock = clock
            $0.restNotification.requestAuthorization = { false }
            $0.restNotification.cancelRestEnd = {}
        }
        await restored.send(.task) {
            $0.loaded = true
            $0.journal.workoutStartedAt = initial
        }
        await restored.send(.timer(.presetTapped(.seconds(90)))) {
            $0.timer.status = .resting(startedAt: next)
            $0.timer.recovery = HeartRateRecovery(targetBPM: 115)
            $0.timer.recoverySetNumber = 1
            $0.journal.restingSince = next
        }
        let end = next.addingTimeInterval(25)
        now.setValue(end)
        let rest = RestRecord(startedAt: next, seconds: 25, setType: .warmup)
        await restored.send(.timer(.skipRest)) {
            $0.timer.elapsed = .seconds(25)
            $0.timer.status = .finished
            $0.timer.setNumber = 2
            $0.journal.restingSince = nil
            $0.journal.rests = [rest]
        }
        #expect(restored.state.timer.displayedTime == .zero)
        let record = WorkoutRecord(id: id, name: "운동", endedAt: end, rests: [rest], startedAt: initial)
        await restored.send(.endWorkout("")) {
            $0.timer = RestTimerFeature.State()
            $0.journal = WorkoutJournal()
            $0.journal.history = [record]
        }
        #expect(WorkoutDate.records(saved.value.history, on: initial) == [record])
        #expect(WorkoutDate.records(saved.value.history, on: next).isEmpty)
    }

    @Test
    func 기록_없이_종료해도_기록과_설정은_유지한다() async {
        var state = WorkoutFeature.State()
        state.journal.history = [WorkoutRecord(id: UUID(), name: "이전 운동", endedAt: start, rests: [])]
        state.journal.presetSeconds = [20, 60, 90, 120, 150, 180, 210]
        state.journal.workoutStartedAt = start
        state.journal.rests = [RestRecord(startedAt: start, seconds: 20)]
        state.timer.setNumber = 2
        let saved = LockIsolated(WorkoutJournal())
        let store = TestStore(initialState: state) {
            WorkoutFeature()
        } withDependencies: {
            $0.workoutJournal.save = { saved.setValue($0) }
        }
        await store.send(.discardWorkout) {
            $0.journal.workoutStartedAt = nil
            $0.journal.rests = []
            $0.timer.setNumber = 1
        }
        #expect(saved.value == store.state.journal)
    }

    @Test
    func 워치가_꺼져_있으면_심박수와_연결_상태를_구독하지_않는다() async {
        let store = TestStore(initialState: RestTimerFeature.State()) {
            RestTimerFeature(watchEnabled: false)
        } withDependencies: {
            $0.watchHeartRate.connectionUpdates = {
                Issue.record("연결 구독이 시작됨")
                return AsyncStream { $0.finish() }
            }
            $0.watchHeartRate.heartRates = {
                Issue.record("심박수 구독이 시작됨")
                return AsyncStream { $0.finish() }
            }
        }
        await store.send(.task)
        await store.finish()
    }

    @Test
    func 재실행할_때_끝난_휴식은_설정한_시간만_한번_기록한다() async {
        var initial = WorkoutJournal()
        initial.fixedSeconds = 42
        initial.restingSince = start
        let saved = initial
        let persisted = LockIsolated(saved)
        let store = TestStore(initialState: WorkoutFeature.State()) {
            WorkoutFeature()
        } withDependencies: {
            $0.date = .constant(self.start.addingTimeInterval(120))
            $0.workoutJournal.load = { persisted.value }
            $0.workoutJournal.save = { persisted.setValue($0) }
        }
        await store.send(.task) {
            $0.loaded = true
            $0.journal = saved
            $0.timer.fixedDuration = .seconds(42)
            $0.timer.status = .resting(startedAt: self.start)
        }
        await store.receive(.timer(.resume)) {
            $0.timer.elapsed = .seconds(120)
            $0.timer.status = .finished
            $0.timer.setNumber = 2
            $0.journal.restingSince = nil
            $0.journal.rests = [RestRecord(startedAt: self.start, seconds: 42, setType: .warmup)]
        }
        await store.send(.timer(.tick))
        await store.send(.task)
        #expect(persisted.value == store.state.journal)
    }

    @Test
    func 진행_중인_휴식을_복원하고_일찍_마치면_실제로_쉰_시간을_기록한다() async {
        let clock = TestClock()
        let now = LockIsolated(start.addingTimeInterval(8))
        let cancelled = LockIsolated(false)
        let saved = LockIsolated(WorkoutJournal())
        var state = WorkoutFeature.State()
        state.timer.status = .resting(startedAt: start)
        state.journal.restingSince = start
        let store = TestStore(initialState: state) {
            WorkoutFeature()
        } withDependencies: {
            $0.date = DateGenerator { now.value }
            $0.continuousClock = clock
            $0.workoutJournal.save = { saved.setValue($0) }
            $0.restNotification.cancelRestEnd = { cancelled.setValue(true) }
        }
        await store.send(.timer(.resume)) { $0.timer.elapsed = .seconds(8) }
        now.setValue(start.addingTimeInterval(9))
        await clock.advance(by: .seconds(1))
        await store.receive(.timer(.tick)) { $0.timer.elapsed = .seconds(9) }
        await store.send(.timer(.skipRest)) {
            $0.timer.status = .finished
            $0.timer.setNumber = 2
            $0.journal.restingSince = nil
            $0.journal.rests = [RestRecord(startedAt: self.start, seconds: 9, setType: .warmup)]
        }
        await store.finish()
        #expect(store.state.timer.displayedTime == .zero)
        #expect(cancelled.value)
        #expect(saved.value == store.state.journal)
    }

    @Test
    func 시간_설정과_시작_시각을_저장하고_취소하면_기록을_남기지_않는다() async {
        let persisted = LockIsolated(WorkoutJournal())
        let store = TestStore(initialState: WorkoutFeature.State()) {
            WorkoutFeature()
        } withDependencies: {
            $0.date = .constant(self.start)
            $0.continuousClock = TestClock()
            $0.restNotification.requestAuthorization = { false }
            $0.restNotification.cancelRestEnd = {}
            $0.workoutJournal.save = { persisted.setValue($0) }
        }
        await store.send(.timer(.fixedDurationTapped(.zero)))
        await store.send(.timer(.fixedDurationTapped(.seconds(37)))) {
            $0.timer.fixedDuration = .seconds(37)
            $0.journal.fixedSeconds = 37
        }
        await store.send(.timer(.startButtonTapped)) {
            $0.timer.status = .resting(startedAt: self.start)
            $0.timer.recovery = HeartRateRecovery(targetBPM: 115)
            $0.timer.recoverySetNumber = 1
            $0.journal.restingSince = self.start
            $0.journal.workoutStartedAt = self.start
        }
        #expect(persisted.value.restingSince == start)
        await store.send(.timer(.stopButtonTapped)) {
            $0.timer.status = .waiting
            $0.journal.restingSince = nil
        }
        #expect(persisted.value == store.state.journal)
        #expect(persisted.value.workoutStartedAt == start)
        await store.send(.discardWorkout) {
            $0.journal.workoutStartedAt = nil
            $0.timer.recovery = nil
            $0.timer.recoverySetNumber = nil
        }
        #expect(persisted.value == store.state.journal)
        #expect(persisted.value.history.isEmpty)
    }

    @Test
    func 운동을_저장하면_세트가_초기화되고_원하는_기록만_삭제한다() async {
        var state = WorkoutFeature.State()
        let rest = RestRecord(startedAt: start, seconds: 30)
        state.journal.rests = [rest]
        state.timer.setNumber = 2
        state.timer.status = .finished
        let id = UUID()
        let end = start.addingTimeInterval(50)
        let persisted = LockIsolated(WorkoutJournal())
        let store = TestStore(initialState: state) {
            WorkoutFeature()
        } withDependencies: {
            $0.uuid = .constant(id)
            $0.date = .constant(end)
            $0.workoutJournal.save = { persisted.setValue($0) }
        }
        await store.send(.endWorkout(" 하체 ", memo: "  스쿼트\n5세트 ")) {
            $0.timer.status = .waiting
            $0.timer.setNumber = 1
            $0.journal.rests = []
            $0.journal.history = [WorkoutRecord(id: id, name: "하체", endedAt: end, rests: [rest], memo: "스쿼트\n5세트")]
        }
        #expect(persisted.value == store.state.journal)
        await store.send(.deleteWorkout(id)) { $0.journal.history = [] }
        #expect(persisted.value.history.isEmpty)
    }

    @Test
    func 저장된_기록을_읽지_못하면_기존_기록을_덮어쓰지_않는다() async {
        struct Corrupt: Error {}
        let store = TestStore(initialState: WorkoutFeature.State()) {
            WorkoutFeature()
        } withDependencies: {
            $0.workoutJournal.load = { throw Corrupt() }
            $0.workoutJournal.save = { _ in Issue.record("기존 기록 덮어쓰기") }
        }
        await store.send(.task) {
            $0.loaded = true
            $0.storageError = true
            $0.storageUnavailable = true
        }
        await store.send(.timer(.fixedDurationTapped(.seconds(15)))) {
            $0.timer.fixedDuration = .seconds(15)
            $0.journal.fixedSeconds = 15
        }
    }

    @Test
    func 시간_편집은_중복과_0초를_거부하고_정렬한_목록을_복원한다() async {
        let saved = LockIsolated(WorkoutJournal())
        let store = TestStore(initialState: WorkoutFeature.State()) {
            WorkoutFeature()
        } withDependencies: {
            $0.workoutJournal.save = { saved.setValue($0) }
        }
        await store.send(.timer(.editPreset(.seconds(30), seconds: 60)))
        await store.send(.timer(.editPreset(.seconds(30), seconds: 0)))
        let seconds = [60, 75, 90, 120, 150, 180, 210]
        await store.send(.timer(.editPreset(.seconds(30), seconds: 75))) {
            $0.timer.presets = seconds.map { .seconds($0) }
            $0.journal.presetSeconds = seconds
        }
        let restored = TestStore(initialState: WorkoutFeature.State()) {
            WorkoutFeature()
        } withDependencies: {
            $0.workoutJournal.load = { saved.value }
        }
        await restored.send(.task) {
            $0.loaded = true
            $0.timer.presets = seconds.map { .seconds($0) }
            $0.journal.presetSeconds = seconds
        }
    }

    @Test
    func 초기화하면_시간_목록만_복원하고_진행_중인_휴식과_운동_기록을_유지한다() async {
        var state = WorkoutFeature.State()
        let seconds = [20, 60, 90, 120, 150, 180, 210]
        state.timer.presets = seconds.map { .seconds($0) }
        state.journal.presetSeconds = seconds
        state.timer.status = .resting(startedAt: start)
        state.journal.restingSince = start
        let rest = RestRecord(startedAt: start.addingTimeInterval(-60), seconds: 30)
        state.journal.rests = [rest]
        state.journal.history = [WorkoutRecord(id: UUID(), name: "하체", endedAt: start, rests: [rest])]
        let journal = state.journal
        let saved = LockIsolated(journal)
        let store = TestStore(initialState: state) {
            WorkoutFeature()
        } withDependencies: {
            $0.workoutJournal.save = { saved.setValue($0) }
        }
        await store.send(.timer(.resetPresets)) {
            $0.timer.presets = RestMode.fixedPresets
            $0.journal.presetSeconds = nil
        }
        #expect(saved.value == store.state.journal)
    }
}
