import ComposableArchitecture
import Domain
import Foundation

/// 세트 사이 휴식 타이머.
@Reducer
public struct RestTimerFeature {
    @ObservableState
    public struct State: Equatable {
        public var mode: RestMode
        /// 지금 진행 중인 세트. 휴식이 끝날 때마다 1씩 오른다.
        public var setNumber: Int
        public var status: Status
        /// 휴식을 시작한 뒤 지난 시간. 초 단위로 내림한다.
        public var elapsed: Duration

        public init(
            mode: RestMode = .fixed(.seconds(90)),
            setNumber: Int = 1,
            status: Status = .waiting,
            elapsed: Duration = .zero
        ) {
            self.mode = mode
            self.setNumber = setNumber
            self.status = status
            self.elapsed = elapsed
        }

        public var isResting: Bool {
            if case .resting = status { true } else { false }
        }

        /// 고정 시간 휴식의 남은 시간. BPM 휴식이면 nil.
        public var remaining: Duration? {
            guard case let .fixed(duration) = mode else { return nil }
            return max(duration - elapsed, .zero)
        }
    }

    public enum Status: Equatable, Sendable {
        case waiting
        case resting(startedAt: Date)
        case finished
    }

    public enum Action: Equatable {
        case fixedDurationTapped(Duration)
        case startButtonTapped
        case stopButtonTapped
        case tick
    }

    @Dependency(\.continuousClock) var clock
    @Dependency(\.date.now) var now
    @Dependency(\.restNotification) var restNotification

    private enum CancelID { case timer }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .fixedDurationTapped(duration):
                guard !state.isResting else { return .none }
                state.mode = .fixed(duration)
                return .none

            case .startButtonTapped:
                guard !state.isResting else { return .none }
                state.status = .resting(startedAt: now)
                state.elapsed = .zero
                return .merge(
                    .run { [clock] send in
                        for await _ in clock.timer(interval: .seconds(1)) {
                            await send(.tick)
                        }
                    }
                    .cancellable(id: CancelID.timer, cancelInFlight: true),
                    scheduleRestEndNotification(for: state.mode)
                )

            case .stopButtonTapped:
                guard state.isResting else { return .none }
                state.status = .waiting
                state.elapsed = .zero
                return .merge(
                    .cancel(id: CancelID.timer),
                    .run { [restNotification] _ in await restNotification.cancelRestEnd() }
                )

            case .tick:
                guard case let .resting(startedAt) = state.status else { return .none }
                // 백그라운드에 있다 돌아와도 맞도록 틱 횟수가 아니라 실제 지난 시간으로 계산한다.
                state.elapsed = .seconds(Int(now.timeIntervalSince(startedAt)))
                guard state.remaining == .zero else { return .none }
                state.status = .finished
                state.setNumber += 1
                return .cancel(id: CancelID.timer)
            }
        }
    }

    /// 고정 시간 휴식이면 끝나는 시점에 로컬 알림을 예약한다. 앱이 백그라운드여도 알린다.
    private func scheduleRestEndNotification(for mode: RestMode) -> Effect<Action> {
        guard case let .fixed(duration) = mode else { return .none }
        return .run { [restNotification] _ in
            guard try await restNotification.requestAuthorization() else { return }
            try await restNotification.scheduleRestEnd(after: duration)
        } catch: { _, _ in
            // 알림을 예약하지 못해도 화면의 타이머는 그대로 동작한다.
        }
    }
}
