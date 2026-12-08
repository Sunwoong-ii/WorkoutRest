#if os(iOS)
import Domain
import Foundation
import HealthKit
import Synchronization

/// iPhone에서 Watch가 미러링한 운동 세션을 받아 연결 상태와 심박수 스트림으로 바꾼다.
/// HealthKit은 미러링 시작 핸들러를 하나만 받으므로 앱 전체에서 하나만 만든다.
final class MirroredWorkoutReceiver: NSObject, HKWorkoutSessionDelegate, Sendable {
    private struct State {
        var connection: WatchConnection = .disconnected
        var session: HKWorkoutSession?
        var connectionSubscribers: [UUID: AsyncStream<WatchConnection>.Continuation] = [:]
        var heartRateSubscribers: [UUID: AsyncStream<HeartRateSample>.Continuation] = [:]
    }

    private let healthStore = HKHealthStore()
    private let state = Mutex(State())

    override init() {
        super.init()
        healthStore.workoutSessionMirroringStartHandler = { [weak self] session in
            self?.didStartMirroring(session)
        }
    }

    /// 연결 상태 변화. 구독하면 현재 상태부터 보낸다. 최신 상태만 의미가 있어 마지막 값만 버퍼에 둔다.
    func connectionUpdates() -> AsyncStream<WatchConnection> {
        let (stream, continuation) = AsyncStream.makeStream(of: WatchConnection.self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        let current = state.withLock { state in
            state.connectionSubscribers[id] = continuation
            return state.connection
        }
        continuation.yield(current)
        continuation.onTermination = { [weak self] _ in
            self?.state.withLock { _ = $0.connectionSubscribers.removeValue(forKey: id) }
        }
        return stream
    }

    /// Watch가 보낸 심박수. 소비가 잠시 밀려도 회복 추이를 잃지 않도록 최근 60개(약 1분)까지 버퍼에 둔다.
    func heartRates() -> AsyncStream<HeartRateSample> {
        let (stream, continuation) = AsyncStream.makeStream(of: HeartRateSample.self, bufferingPolicy: .bufferingNewest(60))
        let id = UUID()
        state.withLock { $0.heartRateSubscribers[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.state.withLock { _ = $0.heartRateSubscribers.removeValue(forKey: id) }
        }
        return stream
    }

    // MARK: - HKWorkoutSessionDelegate

    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        if toState == .ended {
            disconnect(workoutSession)
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {
        disconnect(workoutSession)
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: (any Error)?) {
        disconnect(workoutSession)
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Foundation.Data]) {
        guard isCurrent(workoutSession) else { return }
        // 형식이 다른 데이터(다른 버전의 Watch 앱 등)는 심박수가 아니므로 버린다.
        let samples = data.flatMap { (try? HeartRatePayload.decode($0)) ?? [] }
        let subscribers = state.withLock { Array($0.heartRateSubscribers.values) }
        for sample in samples {
            subscribers.forEach { $0.yield(sample) }
        }
    }

    // MARK: - Private

    private func didStartMirroring(_ session: HKWorkoutSession) {
        session.delegate = self
        state.withLock { $0.session = session }
        publish(.connected)
    }

    /// 이전 세션이 늦게 보낸 종료·데이터 콜백이 새 세션의 상태를 바꾸지 않게 한다.
    private func isCurrent(_ workoutSession: HKWorkoutSession) -> Bool {
        state.withLock { $0.session === workoutSession }
    }

    private func disconnect(_ workoutSession: HKWorkoutSession) {
        guard isCurrent(workoutSession) else { return }
        publish(.disconnected)
    }

    private func publish(_ connection: WatchConnection) {
        let subscribers = state.withLock { state in
            state.connection = connection
            if connection == .disconnected {
                state.session = nil
            }
            return Array(state.connectionSubscribers.values)
        }
        subscribers.forEach { $0.yield(connection) }
    }
}
#endif
