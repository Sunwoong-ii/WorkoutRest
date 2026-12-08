#if os(watchOS)
import Domain
import Foundation
import HealthKit

/// Watch에서 운동 세션을 열어 심박수를 재고, 잰 값을 iPhone으로 미러링한다.
/// HealthKit 객체는 메인 액터에서만 다루고, HealthKit 콜백은 필요한 값만 뽑아 메인 액터로 넘긴다.
@MainActor
final class WorkoutSessionController: NSObject {
    static let shared = WorkoutSessionController()

    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var subscribers: [UUID: AsyncStream<HeartRateSample>.Continuation] = [:]

    func requestAuthorization() async throws {
        try await healthStore.requestAuthorization(
            toShare: [HKObjectType.workoutType()],
            read: [HKQuantityType(.heartRate)]
        )
    }

    func start() async throws {
        guard session == nil else { return }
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

        let startDate = Date()
        session.startActivity(with: startDate)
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
    }

    func end() async {
        guard let session, let builder else { return }
        self.session = nil
        self.builder = nil
        session.end()
        // 운동 기록 저장에 실패해도 세션은 이미 끝났으므로 결과를 기다리기만 한다.
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            builder.endCollection(withEnd: Date()) { _, _ in
                builder.finishWorkout { _, _ in continuation.resume() }
            }
        }
    }

    func subscribe(_ continuation: AsyncStream<HeartRateSample>.Continuation) {
        let id = UUID()
        subscribers[id] = continuation
        continuation.onTermination = { _ in
            Task { @MainActor in WorkoutSessionController.shared.subscribers[id] = nil }
        }
    }

    fileprivate func didMeasure(_ sample: HeartRateSample) {
        subscribers.values.forEach { $0.yield(sample) }
        guard let session, let data = try? HeartRatePayload.encode([sample]) else { return }
        // 보내지 못한 값은 다시 보내지 않는다. 1초 뒤 다음 심박수가 다시 간다.
        session.sendToRemoteWorkoutSession(data: data) { _, _ in }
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
        Task { @MainActor in WorkoutSessionController.shared.didMeasure(sample) }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}

extension WorkoutSessionController: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {}

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {
        Task { @MainActor in await WorkoutSessionController.shared.end() }
    }
}
#endif
