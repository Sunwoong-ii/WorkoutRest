#if os(watchOS)
import Domain
import Foundation
import HealthKit
import Synchronization

/// 이전 세션이 아직 끝나는 중이라 새 세션을 시작할 수 없다.
struct WorkoutSessionBusyError: Error {}

/// Watch에서 운동 세션을 열어 심박수를 재고, 잰 값을 iPhone으로 미러링한다.
/// HealthKit 객체는 메인 액터에서만 다루고, HealthKit 콜백은 필요한 값만 뽑아 메인 액터로 넘긴다.
@MainActor
final class WorkoutSessionController: NSObject {
    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var isEnding = false
    /// 구독은 동기적으로 등록·해제해야 해서 메인 액터 밖에서도 쓰도록 Mutex로 보호한다.
    private let subscribers = Mutex<[UUID: AsyncStream<HeartRateSample>.Continuation]>([:])

    nonisolated override init() {
        super.init()
    }

    func requestAuthorization() async throws {
        try await healthStore.requestAuthorization(
            toShare: [HKObjectType.workoutType()],
            read: [HKQuantityType(.heartRate)]
        )
    }

    func start() async throws {
        guard session == nil, !isEnding else { throw WorkoutSessionBusyError() }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor

        let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: configuration)
        session.delegate = self
        builder.delegate = self
        self.session = session
        self.builder = builder

        do {
            let startDate = Date()
            session.startActivity(with: startDate)
            // HKLiveWorkoutBuilder·HKWorkoutSession은 Sendable이 아니라서, async 버전 대신
            // 완료 핸들러 버전을 메인 액터에서 부르고 continuation으로 기다린다.
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
                builder.beginCollection(withStart: startDate) { _, error in
                    if let error { continuation.resume(throwing: error) } else { continuation.resume() }
                }
            }
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
                session.startMirroringToCompanionDevice { _, error in
                    if let error { continuation.resume(throwing: error) } else { continuation.resume() }
                }
            }
        } catch {
            // 수집이나 미러링을 시작하지 못하면 세션을 남겨 두지 않는다.
            // 남아 있으면 끝낼 방법이 없고 다음 시작도 막힌다.
            self.session = nil
            self.builder = nil
            session.end()
            throw error
        }
    }

    func end() async {
        guard let session, let builder else { return }
        isEnding = true
        defer { isEnding = false }
        self.session = nil
        self.builder = nil
        session.end()
        finishSubscribers()
        // 운동 기록 저장에 실패해도 세션은 이미 끝났으므로 결과를 기다리기만 한다.
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            builder.endCollection(withEnd: Date()) { _, _ in
                builder.finishWorkout { _, _ in continuation.resume() }
            }
        }
    }

    /// 세션 중에 잰 심박수. 세션이 끝나거나 끊기면 스트림도 끝난다.
    /// 화면에는 최신 값만 의미가 있어 마지막 값만 버퍼에 둔다.
    nonisolated func heartRates() -> AsyncStream<HeartRateSample> {
        let (stream, continuation) = AsyncStream.makeStream(of: HeartRateSample.self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        subscribers.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.subscribers.withLock { _ = $0.removeValue(forKey: id) }
        }
        return stream
    }

    private func didMeasure(_ sample: HeartRateSample) {
        let continuations = subscribers.withLock { Array($0.values) }
        continuations.forEach { $0.yield(sample) }
        guard let session, let data = try? HeartRatePayload.encode([sample]) else { return }
        // 보내지 못한 값은 다시 보내지 않는다. 1초 뒤 다음 심박수가 다시 간다.
        session.sendToRemoteWorkoutSession(data: data) { _, _ in }
    }

    /// 사용자가 끝내지 않았는데 세션이 끝나거나 실패하거나 iPhone과 끊겼다.
    private func didInterrupt(sessionID: ObjectIdentifier) async {
        guard let session, ObjectIdentifier(session) == sessionID else { return }
        await end()
    }

    private func finishSubscribers() {
        let continuations = subscribers.withLock { subscribers in
            defer { subscribers.removeAll() }
            return Array(subscribers.values)
        }
        continuations.forEach { $0.finish() }
    }
}

extension WorkoutSessionController: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let heartRateType = HKQuantityType(.heartRate)
        guard collectedTypes.contains(heartRateType),
              let statistics = workoutBuilder.statistics(for: heartRateType),
              let quantity = statistics.mostRecentQuantity()
        else { return }
        let bpm = Int(quantity.doubleValue(for: .count().unitDivided(by: .minute())).rounded())
        let sample = HeartRateSample(bpm: bpm, date: statistics.mostRecentQuantityDateInterval()?.end ?? Date())
        Task { @MainActor [self] in didMeasure(sample) }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}

extension WorkoutSessionController: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        guard toState == .ended else { return }
        let sessionID = ObjectIdentifier(workoutSession)
        Task { @MainActor [self] in await didInterrupt(sessionID: sessionID) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {
        let sessionID = ObjectIdentifier(workoutSession)
        Task { @MainActor [self] in await didInterrupt(sessionID: sessionID) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: (any Error)?) {
        // iPhone에 보낼 수 없으면 Watch에서만 재는 의미가 없어 세션을 끝낸다.
        let sessionID = ObjectIdentifier(workoutSession)
        Task { @MainActor [self] in await didInterrupt(sessionID: sessionID) }
    }
}
#endif
