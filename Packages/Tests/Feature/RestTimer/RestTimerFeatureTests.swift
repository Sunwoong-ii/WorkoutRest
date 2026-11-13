import ComposableArchitecture
import Domain
import Foundation
import RestTimerFeatureImpl
import Testing

@MainActor
struct RestTimerFeatureTests {
    private let start = Date(timeIntervalSince1970: 0)

    @Test
    func 고정_시간을_고르면_휴식_방식이_그_시간으로_바뀐다() async {
        // Given
        let store = TestStore(initialState: RestTimerFeature.State(mode: .fixed(.seconds(90)))) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.fixedDurationTapped(.seconds(60))) {
            $0.mode = .fixed(.seconds(60))
        }
    }

    @Test
    func 고정_시간이_다_지나면_휴식이_끝나고_다음_세트로_넘어간다() async {
        // Given
        let clock = TestClock()
        let now = LockIsolated(start)
        let scheduled = LockIsolated<[Duration]>([])
        let store = TestStore(initialState: RestTimerFeature.State(mode: .fixed(.seconds(2)), setNumber: 3)) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.restNotification.requestAuthorization = { true }
            $0.restNotification.scheduleRestEnd = { duration in scheduled.withValue { $0.append(duration) } }
        }

        // When
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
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
        #expect(scheduled.value == [.seconds(2)])
    }

    @Test
    func 백그라운드에서_돌아오면_실제로_지난_시간으로_휴식을_끝낸다() async {
        // Given
        let clock = TestClock()
        let now = LockIsolated(start)
        let store = TestStore(initialState: RestTimerFeature.State(mode: .fixed(.seconds(90)))) {
            RestTimerFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.restNotification.requestAuthorization = { true }
            $0.restNotification.scheduleRestEnd = { _ in }
        }
        await store.send(.startButtonTapped) {
            $0.status = .resting(startedAt: self.start)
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
        let store = TestStore(initialState: RestTimerFeature.State(mode: .fixed(.seconds(90)))) {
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
            initialState: RestTimerFeature.State(mode: .fixed(.seconds(90)), status: .resting(startedAt: start))
        ) {
            RestTimerFeature()
        }

        // When / Then: 상태가 바뀌지 않는다
        await store.send(.fixedDurationTapped(.seconds(30)))
    }
}
