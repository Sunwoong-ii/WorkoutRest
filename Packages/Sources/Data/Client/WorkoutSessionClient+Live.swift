import Dependencies
import Domain

extension WorkoutSessionClient: DependencyKey {
    #if os(watchOS)
    public static let liveValue: WorkoutSessionClient = {
        let controller = WorkoutSessionController()
        return WorkoutSessionClient(
            requestAuthorization: { try await controller.requestAuthorization() },
            start: { try await controller.start() },
            end: { await controller.end() },
            heartRates: { controller.heartRates() }
        )
    }()
    #else
    /// iPhone은 운동 세션을 직접 열지 않고 Watch가 미러링한 세션을 받는다(WatchHeartRateClient).
    public static let liveValue = WorkoutSessionClient(
        requestAuthorization: {},
        start: {},
        end: {},
        heartRates: { AsyncStream { $0.finish() } }
    )
    #endif
}
