import Dependencies
import Domain

extension WorkoutSessionClient: DependencyKey {
    #if os(watchOS)
    public static let liveValue = WorkoutSessionClient(
        requestAuthorization: { try await WorkoutSessionController.shared.requestAuthorization() },
        start: { try await WorkoutSessionController.shared.start() },
        end: { await WorkoutSessionController.shared.end() },
        heartRates: {
            AsyncStream { continuation in
                Task { @MainActor in WorkoutSessionController.shared.subscribe(continuation) }
            }
        }
    )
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
