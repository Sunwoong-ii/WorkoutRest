import Dependencies
import DependenciesMacros

/// Watch에서 운동 세션으로 심박수를 재고 iPhone에 미러링하는 계약. 실제 구현은 Data에 있다.
@DependencyClient
public struct WorkoutSessionClient: Sendable {
    /// 심박수를 읽고 운동을 기록할 HealthKit 권한을 요청한다.
    public var requestAuthorization: @Sendable () async throws -> Void
    /// 운동 세션을 시작하고 iPhone으로 미러링한다.
    public var start: @Sendable () async throws -> Void
    /// 운동 세션을 끝낸다. 진행 중인 세션이 없으면 아무것도 하지 않는다.
    public var end: @Sendable () async -> Void
    /// 세션 중에 잰 심박수.
    public var heartRates: @Sendable () -> AsyncStream<HeartRateSample> = { AsyncStream { $0.finish() } }
}

extension WorkoutSessionClient: TestDependencyKey {
    public static let testValue = WorkoutSessionClient()

    public static let previewValue = WorkoutSessionClient(
        requestAuthorization: {},
        start: {},
        end: {},
        heartRates: { AsyncStream { $0.finish() } }
    )
}

extension DependencyValues {
    public var workoutSession: WorkoutSessionClient {
        get { self[WorkoutSessionClient.self] }
        set { self[WorkoutSessionClient.self] = newValue }
    }
}
