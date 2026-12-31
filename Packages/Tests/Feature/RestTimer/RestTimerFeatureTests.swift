import ComposableArchitecture
import Domain
import Foundation
import RestTimerFeatureImpl
import Testing

@MainActor
struct RestTimerFeatureTests {
    private let start = Date(timeIntervalSince1970: 0)

    // MARK: - 고정 시간 휴식

    @Test
    func 고정_시간을_고르면_그_시간으로_쉰다() async {
        // Given
        let store = TestStore(initialState: RestTimerFeature.State(fixedDuration: .seconds(90))) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.fixedDurationTapped(.seconds(60))) {
            $0.fixedDuration = .seconds(60)
        }
    }

    @Test
    func 고정_시간이_다_지나면_휴식이_끝나고_다음_세트로_넘어간다() async {
        // Given
        let clock = TestClock()
        let now = LockIsolated(start)
        let store = TestStore(initialState: RestTimerFeature.State(fixedDuration: .seconds(90), setNumber: 3)) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.restNotification.requestAuthorization = { true }
            $0.restNotification.scheduleRestEnd = { _ in }
        }

        // When
        await store.send(.presetTapped(.seconds(2))) {
            $0.fixedDuration = .seconds(2)
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115)
            $0.recoverySetNumber = 3
        }
        now.setValue(start.addingTimeInterval(1))
        await clock.advance(by: .seconds(1))
        await store.receive(.tick) {
            $0.elapsed = .seconds(1)
        }
        now.setValue(start.addingTimeInterval(2))
        await clock.advance(by: .seconds(1))

        // Then
        await store.receive(.tick) {
            $0.elapsed = .seconds(2)
            $0.status = .finished
            $0.setNumber = 4
        }
    }

    @Test
    func 휴식_중_시간을_바꾸면_같은_세트에서_새_알림을_예약한다() async {
        // Given
        let clock = TestClock()
        let now = LockIsolated(start)
        let scheduled = LockIsolated<[Duration]>([])
        let store = TestStore(initialState: RestTimerFeature.State(fixedDuration: .seconds(90))) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.restNotification.requestAuthorization = { true }
            $0.restNotification.scheduleRestEnd = { duration in scheduled.withValue { $0.append(duration) } }
            $0.restNotification.cancelRestEnd = {}
        }

        // When
        await store.send(.presetTapped(.seconds(90))) {
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115)
            $0.recoverySetNumber = 1
        }
        now.setValue(start.addingTimeInterval(1))
        await clock.advance(by: .seconds(1))
        await store.receive(.tick) {
            $0.elapsed = .seconds(1)
        }

        // Then
        #expect(scheduled.value == [.seconds(90)])
        await store.send(.presetTapped(.seconds(30))) {
            $0.fixedDuration = .seconds(30)
            $0.status = .resting(startedAt: self.start.addingTimeInterval(1))
            $0.elapsed = .zero
        }
        await clock.advance(by: .milliseconds(100))
        #expect(store.state.remaining == .seconds(30))
        #expect(scheduled.value == [.seconds(90), .seconds(30)])
        await store.send(.stopButtonTapped) {
            $0.status = .waiting
            $0.elapsed = .zero
        }
    }

    @Test
    func 알림_권한_응답을_기다린_시간만큼_빼고_알림을_예약한다() async {
        // Given: 사용자가 권한 창에 10초 뒤 응답한다
        let clock = TestClock()
        let now = LockIsolated(start)
        let scheduled = LockIsolated<[Duration]>([])
        let store = TestStore(initialState: RestTimerFeature.State(fixedDuration: .seconds(90))) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.restNotification.requestAuthorization = {
                now.setValue(self.start.addingTimeInterval(10))
                return true
            }
            $0.restNotification.scheduleRestEnd = { duration in scheduled.withValue { $0.append(duration) } }
            $0.restNotification.cancelRestEnd = {}
        }

        // When
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115)
            $0.recoverySetNumber = 1
        }
        await clock.advance(by: .seconds(1))
        await store.receive(.tick) {
            $0.elapsed = .seconds(10)
        }

        // Then: 화면 타이머와 같은 시각(시작 후 90초)에 울린다
        #expect(scheduled.value == [.seconds(80)])
        await store.send(.stopButtonTapped) {
            $0.status = .waiting
            $0.elapsed = .zero
        }
    }

    @Test
    func 알림_권한_응답_전에_정지하면_알림을_예약하지_않는다() async {
        // Given: 권한 창이 5초 동안 떠 있다
        let clock = TestClock()
        let scheduled = LockIsolated<[Duration]>([])
        let store = TestStore(initialState: RestTimerFeature.State(fixedDuration: .seconds(90))) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = .constant(start)
            $0.restNotification.requestAuthorization = {
                try await clock.sleep(for: .seconds(5))
                return true
            }
            $0.restNotification.scheduleRestEnd = { duration in scheduled.withValue { $0.append(duration) } }
            $0.restNotification.cancelRestEnd = {}
        }
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115)
            $0.recoverySetNumber = 1
        }

        // When
        await store.send(.stopButtonTapped) {
            $0.status = .waiting
        }
        await clock.advance(by: .seconds(5))

        // Then
        await store.finish()
        #expect(scheduled.value.isEmpty)
    }

    @Test
    func 휴식이_끝나_세트가_올라도_회복_기록은_휴식한_세트_번호를_가진다() async {
        // Given: 2세트를 마치고 1초 휴식을 시작한다
        let clock = TestClock()
        let now = LockIsolated(start)
        let store = TestStore(initialState: RestTimerFeature.State(fixedDuration: .seconds(1), setNumber: 2)) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.restNotification.requestAuthorization = { true }
            $0.restNotification.scheduleRestEnd = { _ in }
        }
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115)
            $0.recoverySetNumber = 2
        }

        // When
        now.setValue(start.addingTimeInterval(1))
        await clock.advance(by: .seconds(1))

        // Then: 다음 세트로 넘어가도 기록은 2세트 뒤의 휴식이다
        await store.receive(.tick) {
            $0.elapsed = .seconds(1)
            $0.status = .finished
            $0.setNumber = 3
        }
        #expect(store.state.recoverySetNumber == 2)
    }

    @Test
    func 백그라운드에서_돌아오면_실제로_지난_시간으로_휴식을_끝낸다() async {
        // Given
        let clock = TestClock()
        let now = LockIsolated(start)
        let store = TestStore(initialState: RestTimerFeature.State(fixedDuration: .seconds(90))) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.restNotification.requestAuthorization = { true }
            $0.restNotification.scheduleRestEnd = { _ in }
        }
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115)
            $0.recoverySetNumber = 1
        }

        // When: 틱은 한 번만 왔지만 실제로는 100초가 지났다
        now.setValue(start.addingTimeInterval(100))
        await clock.advance(by: .seconds(1))

        // Then
        await store.receive(.tick) {
            $0.elapsed = .seconds(100)
            $0.status = .finished
            $0.setNumber = 2
        }
    }

    @Test
    func 휴식_중에_정지하면_대기_상태로_돌아가고_알림을_취소한다() async {
        // Given
        let clock = TestClock()
        let cancelCount = LockIsolated(0)
        let store = TestStore(initialState: RestTimerFeature.State(fixedDuration: .seconds(90))) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = .constant(start)
            $0.restNotification.requestAuthorization = { true }
            $0.restNotification.scheduleRestEnd = { _ in }
            $0.restNotification.cancelRestEnd = { cancelCount.withValue { $0 += 1 } }
        }
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115)
            $0.recoverySetNumber = 1
        }

        // When
        await store.send(.stopButtonTapped) {
            $0.status = .waiting
        }

        // Then
        await store.finish()
        #expect(cancelCount.value == 1)
    }

    @Test
    func 휴식_중에는_고정_시간을_바꿀_수_없다() async {
        // Given
        let store = TestStore(
            initialState: RestTimerFeature.State(fixedDuration: .seconds(90), status: .resting(startedAt: start))
        ) {
            RestTimerFeature()
        }

        // When / Then: 상태가 바뀌지 않는다
        await store.send(.fixedDurationTapped(.seconds(30)))
    }

    // MARK: - 휴식이 끝난 뒤

    @Test
    func 휴식이_끝난_뒤_고정_시간을_고르면_대기_상태로_돌아가고_지난_시간을_지운다() async {
        // Given: 1분 30초 휴식이 끝난 상태
        let store = TestStore(
            initialState: RestTimerFeature.State(
                fixedDuration: .seconds(90),
                setNumber: 2,
                status: .finished,
                elapsed: .seconds(90)
            )
        ) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.fixedDurationTapped(.seconds(120))) {
            $0.fixedDuration = .seconds(120)
            $0.status = .waiting
            $0.elapsed = .zero
        }
        #expect(store.state.remaining == .seconds(120))
    }

    @Test
    func 휴식이_끝난_뒤_BPM_모드를_고르면_대기_상태로_돌아가고_지난_시간을_지운다() async {
        // Given: 1분 30초 휴식이 끝난 상태
        let store = TestStore(
            initialState: RestTimerFeature.State(
                fixedDuration: .seconds(90),
                setNumber: 2,
                status: .finished,
                elapsed: .seconds(90),
                watchConnection: .connected
            )
        ) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.heartRateModeTapped) {
            $0.isHeartRateMode = true
            $0.status = .waiting
            $0.elapsed = .zero
        }
    }

    @Test
    func BPM_휴식이_끝난_뒤_연결이_끊기면_고정_시간_대기_상태로_돌아간다() async {
        // Given: BPM 휴식이 2분 만에 끝난 상태
        let store = TestStore(
            initialState: RestTimerFeature.State(
                fixedDuration: .seconds(90),
                isHeartRateMode: true,
                setNumber: 2,
                status: .finished,
                elapsed: .seconds(120),
                watchConnection: .connected
            )
        ) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.watchConnectionChanged(.disconnected)) {
            $0.watchConnection = .disconnected
            $0.isHeartRateMode = false
            $0.status = .waiting
            $0.elapsed = .zero
        }
    }

    // MARK: - Watch 연결과 심박수

    @Test
    func Watch_연결_상태를_받으면_상태에_반영한다() async {
        // Given
        let store = TestStore(initialState: RestTimerFeature.State()) {
            RestTimerFeature(watchEnabled: true)
        } withDependencies: {
            $0.watchHeartRate.connectionUpdates = {
                AsyncStream {
                    $0.yield(.connected)
                    $0.finish()
                }
            }
            $0.watchHeartRate.heartRates = { AsyncStream { $0.finish() } }
        }

        // When
        await store.send(.task)

        // Then
        await store.receive(.watchConnectionChanged(.connected)) {
            $0.watchConnection = .connected
        }
    }

    @Test
    func 심박수를_받으면_최근_심박수로_반영한다() async {
        // Given
        let sample = HeartRateSample(bpm: 128, date: start)
        let store = TestStore(initialState: RestTimerFeature.State()) {
            RestTimerFeature(watchEnabled: true)
        } withDependencies: {
            $0.watchHeartRate.connectionUpdates = { AsyncStream { $0.finish() } }
            $0.watchHeartRate.heartRates = {
                AsyncStream {
                    $0.yield(sample)
                    $0.finish()
                }
            }
        }

        // When
        await store.send(.task)

        // Then
        await store.receive(.heartRateReceived(sample)) {
            $0.latestHeartRate = sample
        }
    }

    @Test
    func Watch_연결이_끊기면_대기_중인_BPM_모드를_고정_시간으로_되돌린다() async {
        // Given
        let store = TestStore(
            initialState: RestTimerFeature.State(isHeartRateMode: true, watchConnection: .connected)
        ) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.watchConnectionChanged(.disconnected)) {
            $0.watchConnection = .disconnected
            $0.isHeartRateMode = false
        }
    }

    @Test
    func Watch_연결이_끊기면_최근_심박수를_지운다() async {
        // Given
        let store = TestStore(
            initialState: RestTimerFeature.State(
                watchConnection: .connected,
                latestHeartRate: HeartRateSample(bpm: 128, date: start)
            )
        ) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.watchConnectionChanged(.disconnected)) {
            $0.watchConnection = .disconnected
            $0.latestHeartRate = nil
        }
    }

    @Test
    func BPM_휴식_중_연결이_끊긴_뒤_정지하면_고정_시간_모드로_돌아간다() async {
        // Given: BPM 휴식 중에 연결이 끊겼다
        let store = TestStore(
            initialState: RestTimerFeature.State(
                isHeartRateMode: true,
                status: .resting(startedAt: start),
                watchConnection: .connected
            )
        ) {
            RestTimerFeature()
        } withDependencies: {
            $0.restNotification.cancelRestEnd = {}
        }
        await store.send(.watchConnectionChanged(.disconnected)) {
            $0.watchConnection = .disconnected
        }

        // When / Then
        await store.send(.stopButtonTapped) {
            $0.status = .waiting
            $0.isHeartRateMode = false
        }
    }

    @Test
    func Watch가_미연결이면_BPM_모드를_고를_수_없다() async {
        // Given
        let store = TestStore(initialState: RestTimerFeature.State(watchConnection: .disconnected)) {
            RestTimerFeature()
        }

        // When / Then: 상태가 바뀌지 않는다
        await store.send(.heartRateModeTapped)
    }

    // MARK: - BPM 휴식

    @Test
    func Watch가_연결돼_있으면_BPM_모드를_고를_수_있다() async {
        // Given
        let store = TestStore(initialState: RestTimerFeature.State(watchConnection: .connected)) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.heartRateModeTapped) {
            $0.isHeartRateMode = true
        }
        #expect(store.state.mode == .heartRate(targetBPM: 115))
    }

    @Test
    func BPM_모드에서_고정_시간을_고르면_고정_시간_모드로_바뀐다() async {
        // Given
        let store = TestStore(
            initialState: RestTimerFeature.State(isHeartRateMode: true, watchConnection: .connected)
        ) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.fixedDurationTapped(.seconds(60))) {
            $0.fixedDuration = .seconds(60)
            $0.isHeartRateMode = false
        }
    }

    @Test
    func 목표_BPM을_바꾸면_BPM_휴식의_목표가_바뀐다() async {
        // Given
        let store = TestStore(
            initialState: RestTimerFeature.State(targetBPM: 115, isHeartRateMode: true, watchConnection: .connected)
        ) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.targetBPMChanged(120)) {
            $0.targetBPM = 120
        }
        #expect(store.state.mode == .heartRate(targetBPM: 120))
    }

    @Test
    func BPM_휴식_중_심박수가_목표_이하로_내려오면_휴식이_끝나고_다음_세트로_넘어간다() async {
        // Given
        let atStart = HeartRateSample(bpm: 130, date: start)
        let falling = HeartRateSample(bpm: 120, date: start.addingTimeInterval(10))
        let recovered = HeartRateSample(bpm: 115, date: start.addingTimeInterval(20))
        let store = TestStore(
            initialState: RestTimerFeature.State(
                targetBPM: 115,
                isHeartRateMode: true,
                watchConnection: .connected,
                latestHeartRate: atStart
            )
        ) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = TestClock()
            $0.date = .constant(start)
            $0.restNotification.requestAuthorization = { true }
            $0.restNotification.notifyRestEnd = {}
        }
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115, samples: [atStart])
            $0.recoverySetNumber = 1
        }
        await store.send(.heartRateReceived(falling)) {
            $0.latestHeartRate = falling
            $0.recovery?.record(falling)
        }

        // When
        await store.send(.heartRateReceived(recovered)) {
            // Then
            $0.latestHeartRate = recovered
            $0.recovery?.record(recovered)
            $0.status = .finished
            $0.setNumber = 2
        }
    }

    @Test
    func BPM_휴식을_시작해도_알림_권한을_요청한다() async {
        // Given
        let clock = TestClock()
        let requested = LockIsolated(0)
        let store = TestStore(
            initialState: RestTimerFeature.State(isHeartRateMode: true, watchConnection: .connected)
        ) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = .constant(start)
            $0.restNotification.requestAuthorization = {
                requested.withValue { $0 += 1 }
                return true
            }
            $0.restNotification.cancelRestEnd = {}
        }

        // When
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115)
            $0.recoverySetNumber = 1
        }
        // 권한 요청 effect가 돌 수 있게 한 틱 지나게 한 뒤 정지한다
        await clock.advance(by: .seconds(1))
        await store.receive(.tick)
        await store.send(.stopButtonTapped) {
            $0.status = .waiting
        }
        await store.finish()

        // Then: 권한만 받고, 끝나는 시점을 몰라 예약하지는 않는다 (scheduleRestEnd는 기본값이라 불리면 실패)
        #expect(requested.value == 1)
    }

    @Test
    func BPM_휴식이_끝나면_바로_종료_알림을_보낸다() async {
        // Given: BPM 휴식 중이고 목표는 115
        let notified = LockIsolated(0)
        let store = TestStore(
            initialState: RestTimerFeature.State(
                targetBPM: 115,
                isHeartRateMode: true,
                status: .resting(startedAt: start),
                watchConnection: .connected,
                recovery: HeartRateRecovery(targetBPM: 115)
            )
        ) {
            RestTimerFeature()
        } withDependencies: {
            $0.restNotification.notifyRestEnd = { notified.withValue { $0 += 1 } }
        }
        let recovered = HeartRateSample(bpm: 110, date: start.addingTimeInterval(30))

        // When
        await store.send(.heartRateReceived(recovered)) {
            $0.latestHeartRate = recovered
            $0.recovery?.record(recovered)
            $0.status = .finished
            $0.setNumber = 2
        }

        // Then
        await store.finish()
        #expect(notified.value == 1)
    }

    @Test
    func BPM_휴식_중에는_지난_시간이_늘어난다() async {
        // Given
        let clock = TestClock()
        let now = LockIsolated(start)
        let store = TestStore(
            initialState: RestTimerFeature.State(isHeartRateMode: true, watchConnection: .connected)
        ) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.restNotification.requestAuthorization = { true }
            $0.restNotification.cancelRestEnd = {}
        }
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
            $0.recovery = HeartRateRecovery(targetBPM: 115)
            $0.recoverySetNumber = 1
        }

        // When
        now.setValue(start.addingTimeInterval(1))
        await clock.advance(by: .seconds(1))

        // Then
        await store.receive(.tick) {
            $0.elapsed = .seconds(1)
        }
        #expect(store.state.remaining == nil)
        await store.send(.stopButtonTapped) {
            $0.status = .waiting
            $0.elapsed = .zero
        }
    }

    @Test
    func 이미_목표_이하일_때_BPM_휴식을_시작하면_바로_끝난다() async {
        // Given
        let calm = HeartRateSample(bpm: 110, date: start)
        let store = TestStore(
            initialState: RestTimerFeature.State(
                targetBPM: 115,
                isHeartRateMode: true,
                watchConnection: .connected,
                latestHeartRate: calm
            )
        ) {
            RestTimerFeature()
        } withDependencies: {
            $0.date = .constant(start)
        }

        // When / Then
        await store.send(.startButtonTapped) {
            $0.status = .finished
            $0.recovery = HeartRateRecovery(targetBPM: 115, samples: [calm])
            $0.recoverySetNumber = 1
            $0.setNumber = 2
        }
    }
}
