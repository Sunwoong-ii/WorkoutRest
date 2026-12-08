import ComposableArchitecture
import Domain

/// Watch에서 운동 세션으로 심박수를 재고 iPhone에 보내는 화면.
@Reducer
public struct WatchSessionFeature {
    @ObservableState
    public struct State: Equatable {
        public var status: Status
        public var latestHeartRate: HeartRateSample?
        public var error: SessionError?

        public init(status: Status = .idle, latestHeartRate: HeartRateSample? = nil, error: SessionError? = nil) {
            self.status = status
            self.latestHeartRate = latestHeartRate
            self.error = error
        }
    }

    public enum SessionError: Equatable, Sendable {
        /// 권한, 수집, 미러링 중 하나를 시작하지 못했다.
        case couldNotStart
        /// 측정 중에 세션이 끝나거나 iPhone과 끊겼다.
        case interrupted
    }

    public enum Status: Equatable, Sendable {
        case idle
        case starting
        case measuring
    }

    public enum Action: Equatable {
        case startButtonTapped
        case endButtonTapped
        case sessionStarted
        case sessionFailed
        case sessionInterrupted
        case heartRateReceived(HeartRateSample)
        case errorDismissed
    }

    @Dependency(\.workoutSession) var workoutSession

    private enum CancelID { case heartRates }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .startButtonTapped:
                guard state.status == .idle else { return .none }
                state.status = .starting
                state.error = nil
                return .run { [workoutSession] send in
                    try await workoutSession.requestAuthorization()
                    try await workoutSession.start()
                    await send(.sessionStarted)
                } catch: { _, send in
                    await send(.sessionFailed)
                }

            case .sessionStarted:
                state.status = .measuring
                return .run { [workoutSession] send in
                    for await sample in workoutSession.heartRates() {
                        await send(.heartRateReceived(sample))
                    }
                    // 스트림이 끝났다면 세션이 끊긴 것이다. 사용자가 끝낸 경우에는 이 effect가
                    // 취소되어 이 액션은 보내지지 않는다.
                    await send(.sessionInterrupted)
                }
                .cancellable(id: CancelID.heartRates, cancelInFlight: true)

            case .sessionFailed:
                state.status = .idle
                state.error = .couldNotStart
                return .none

            case .sessionInterrupted:
                guard state.status == .measuring else { return .none }
                state.status = .idle
                state.latestHeartRate = nil
                state.error = .interrupted
                return .none

            case let .heartRateReceived(sample):
                guard state.status == .measuring else { return .none }
                state.latestHeartRate = sample
                return .none

            case .endButtonTapped:
                guard state.status == .measuring else { return .none }
                state.status = .idle
                state.latestHeartRate = nil
                return .merge(
                    .cancel(id: CancelID.heartRates),
                    .run { [workoutSession] _ in await workoutSession.end() }
                )

            case .errorDismissed:
                state.error = nil
                return .none
            }
        }
    }
}
