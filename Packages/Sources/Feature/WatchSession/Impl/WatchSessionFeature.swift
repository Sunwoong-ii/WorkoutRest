import ComposableArchitecture
import Domain

/// Watch에서 운동 세션으로 심박수를 재고 iPhone에 보내는 화면.
@Reducer
public struct WatchSessionFeature {
    @ObservableState
    public struct State: Equatable {
        public var status: Status
        public var latestHeartRate: HeartRateSample?
        public var isShowingError: Bool

        public init(status: Status = .idle, latestHeartRate: HeartRateSample? = nil, isShowingError: Bool = false) {
            self.status = status
            self.latestHeartRate = latestHeartRate
            self.isShowingError = isShowingError
        }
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
                state.isShowingError = false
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
                }
                .cancellable(id: CancelID.heartRates, cancelInFlight: true)

            case .sessionFailed:
                state.status = .idle
                state.isShowingError = true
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
                state.isShowingError = false
                return .none
            }
        }
    }
}
