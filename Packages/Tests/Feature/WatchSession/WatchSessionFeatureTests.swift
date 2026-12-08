import ComposableArchitecture
import Domain
import Foundation
import Testing
import WatchSessionFeatureImpl

@MainActor
struct WatchSessionFeatureTests {
    private let sample = HeartRateSample(bpm: 128, date: Date(timeIntervalSince1970: 0))

    @Test
    func 측정을_시작하면_권한을_받고_세션을_시작해_측정_중이_된다() async {
        // Given
        let started = LockIsolated(false)
        let store = TestStore(initialState: WatchSessionFeature.State()) {
            WatchSessionFeature()
        } withDependencies: {
            $0.workoutSession.requestAuthorization = {}
            $0.workoutSession.start = { started.setValue(true) }
            $0.workoutSession.heartRates = { AsyncStream { _ in } }
        }

        // When
        await store.send(.startButtonTapped) {
            $0.status = .starting
        }

        // Then
        await store.receive(.sessionStarted) {
            $0.status = .measuring
        }
        #expect(started.value)
        await store.skipInFlightEffects()
    }

    @Test
    func 측정_중에_심박수를_받으면_최근_심박수로_보여준다() async {
        // Given
        let store = TestStore(initialState: WatchSessionFeature.State(status: .measuring)) {
            WatchSessionFeature()
        } withDependencies: {
            $0.workoutSession.heartRates = {
                AsyncStream { $0.yield(self.sample) }
            }
        }

        // When
        await store.send(.sessionStarted)

        // Then
        await store.receive(.heartRateReceived(sample)) {
            $0.latestHeartRate = self.sample
        }
        await store.skipInFlightEffects()
    }

    @Test
    func 권한을_받지_못하면_측정하지_않고_오류를_보여준다() async {
        // Given
        struct Denied: Error {}
        let store = TestStore(initialState: WatchSessionFeature.State()) {
            WatchSessionFeature()
        } withDependencies: {
            $0.workoutSession.requestAuthorization = { throw Denied() }
        }

        // When
        await store.send(.startButtonTapped) {
            $0.status = .starting
        }

        // Then
        await store.receive(.sessionFailed) {
            $0.status = .idle
            $0.error = .couldNotStart
        }
    }

    @Test
    func 권한은_받았지만_세션을_시작하지_못하면_시작_실패_오류를_보여준다() async {
        // Given: 미러링을 시작하지 못한다
        struct MirroringFailed: Error {}
        let store = TestStore(initialState: WatchSessionFeature.State()) {
            WatchSessionFeature()
        } withDependencies: {
            $0.workoutSession.requestAuthorization = {}
            $0.workoutSession.start = { throw MirroringFailed() }
        }

        // When
        await store.send(.startButtonTapped) {
            $0.status = .starting
        }

        // Then
        await store.receive(.sessionFailed) {
            $0.status = .idle
            $0.error = .couldNotStart
        }
    }

    @Test
    func 측정_중이_아니면_받은_심박수를_무시한다() async {
        // Given
        let store = TestStore(initialState: WatchSessionFeature.State(status: .idle)) {
            WatchSessionFeature()
        }

        // When / Then: 상태가 바뀌지 않는다
        await store.send(.heartRateReceived(sample))
    }

    @Test
    func 오류_알림을_닫으면_오류가_사라진다() async {
        // Given
        let store = TestStore(initialState: WatchSessionFeature.State(error: .interrupted)) {
            WatchSessionFeature()
        }

        // When / Then
        await store.send(.errorDismissed) {
            $0.error = nil
        }
    }

    @Test
    func 측정_중_세션이_끊기면_대기로_돌아가고_끊김_오류를_보여준다() async {
        // Given: 세션이 끝나 심박수 스트림이 끝난다
        let store = TestStore(
            initialState: WatchSessionFeature.State(status: .measuring, latestHeartRate: sample)
        ) {
            WatchSessionFeature()
        } withDependencies: {
            $0.workoutSession.heartRates = { AsyncStream { $0.finish() } }
        }

        // When
        await store.send(.sessionStarted)

        // Then
        await store.receive(.sessionInterrupted) {
            $0.status = .idle
            $0.latestHeartRate = nil
            $0.error = .interrupted
        }
    }

    @Test
    func 측정을_끝내면_세션을_끝내고_대기_상태로_돌아간다() async {
        // Given
        let ended = LockIsolated(false)
        let store = TestStore(
            initialState: WatchSessionFeature.State(status: .measuring, latestHeartRate: sample)
        ) {
            WatchSessionFeature()
        } withDependencies: {
            $0.workoutSession.end = { ended.setValue(true) }
        }

        // When
        await store.send(.endButtonTapped) {
            $0.status = .idle
            $0.latestHeartRate = nil
        }

        // Then
        await store.finish()
        #expect(ended.value)
    }
}
