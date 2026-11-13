import ComposableArchitecture

/// 세트 사이 휴식 타이머. 지금은 휴식 시간을 고르는 동작만 있다.
@Reducer
public struct RestTimerFeature {
    @ObservableState
    public struct State: Equatable {
        public var restDuration: Duration

        public init(restDuration: Duration = .seconds(90)) {
            self.restDuration = restDuration
        }
    }

    public enum Action: Equatable {
        case restDurationSelected(Duration)
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .restDurationSelected(duration):
                state.restDuration = duration
                return .none
            }
        }
    }
}
