import ComposableArchitecture
import Domain
import Foundation
import OSLog

private let notificationLog = Logger(subsystem: "com.woong.WorkoutRest", category: "RestNotification")

/// 세트 사이 휴식 타이머.
@Reducer
public struct RestTimerFeature {
    @ObservableState
    public struct State: Equatable {
        /// 고정 시간 휴식에서 고른 시간. BPM 모드에서 돌아올 때도 이 값을 쓴다.
        public internal(set) var presets = RestMode.fixedPresets
        public var fixedDuration: Duration
        public var targetBPM: Int
        public var isHeartRateMode: Bool
        /// 지금 진행 중인 세트. 휴식이 끝날 때마다 1씩 오른다.
        public var setNumber: Int
        public var status: Status
        /// 휴식을 시작한 뒤 지난 시간. 초 단위로 내림한다.
        public var elapsed: Duration
        public var watchConnection: WatchConnection
        public var latestHeartRate: HeartRateSample?
        /// 가장 최근 휴식의 심박수 회복 기록. 휴식을 새로 시작하면 다시 쌓는다.
        public var recovery: HeartRateRecovery?
        /// recovery가 몇 세트를 마친 뒤의 휴식인지. 휴식이 끝나면 setNumber는 오르지만 이 값은 남는다.
        public var recoverySetNumber: Int?

        public init(
            fixedDuration: Duration = .seconds(90),
            targetBPM: Int = 115,
            isHeartRateMode: Bool = false,
            setNumber: Int = 1,
            status: Status = .waiting,
            elapsed: Duration = .zero,
            watchConnection: WatchConnection = .disconnected,
            latestHeartRate: HeartRateSample? = nil,
            recovery: HeartRateRecovery? = nil,
            recoverySetNumber: Int? = nil
        ) {
            self.fixedDuration = fixedDuration
            self.targetBPM = targetBPM
            self.isHeartRateMode = isHeartRateMode
            self.setNumber = setNumber
            self.status = status
            self.elapsed = elapsed
            self.watchConnection = watchConnection
            self.latestHeartRate = latestHeartRate
            self.recovery = recovery
            self.recoverySetNumber = recoverySetNumber
        }

        public var mode: RestMode {
            isHeartRateMode ? .heartRate(targetBPM: targetBPM) : .fixed(fixedDuration)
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
        case task
        case resetPresets
        case editPreset(Duration, seconds: Int)
        case presetTapped(Duration)
        case lockScreenPreset(Duration)
        case fixedDurationTapped(Duration)
        case heartRateModeTapped
        case targetBPMChanged(Int)
        case startButtonTapped
        case stopButtonTapped
        case resume
        case skipRest
        case tick
        case watchConnectionChanged(WatchConnection)
        case heartRateReceived(HeartRateSample)
    }

    @Dependency(\.continuousClock) var clock
    @Dependency(\.date) var date
    @Dependency(\.restNotification) var restNotification
    @Dependency(\.watchHeartRate) var watchHeartRate

    private enum CancelID { case timer, notification }

    private let watchEnabled: Bool

    public init(watchEnabled: Bool = WorkoutOptions.watchEnabled) {
        self.watchEnabled = watchEnabled
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                guard watchEnabled else { return .none }
                return .merge(
                    .run { [watchHeartRate] send in
                        for await connection in watchHeartRate.connectionUpdates() {
                            await send(.watchConnectionChanged(connection))
                        }
                    },
                    .run { [watchHeartRate] send in
                        for await sample in watchHeartRate.heartRates() {
                            await send(.heartRateReceived(sample))
                        }
                    }
                )

            case let .fixedDurationTapped(duration):
                guard !state.isResting, duration > .zero else { return .none }
                state.fixedDuration = duration
                state.isHeartRateMode = false
                prepareNextRest(&state)
                return .none

            case .heartRateModeTapped:
                guard !state.isResting, state.watchConnection == .connected else { return .none }
                state.isHeartRateMode = true
                prepareNextRest(&state)
                return .none

            case let .targetBPMChanged(bpm):
                guard !state.isResting else { return .none }
                state.targetBPM = bpm
                prepareNextRest(&state)
                return .none

            case .resetPresets:
                state.presets = RestMode.fixedPresets
                return .none

            case let .editPreset(original, seconds):
                let updated = Duration.seconds(seconds)
                guard (1..<3600).contains(seconds),
                      let index = state.presets.firstIndex(of: original),
                      !state.presets.contains(updated) else { return .none }
                state.presets[index] = updated
                state.presets.sort()
                return .none

            case let .presetTapped(duration), let .lockScreenPreset(duration):
                guard duration > .zero, !(state.isResting && state.isHeartRateMode) else { return .none }
                // 앱이 잠든 사이 만료된 휴식은 먼저 기록한다.
                if case let .resting(start) = state.status,
                   date.now.timeIntervalSince(start) >= Double(state.fixedDuration.components.seconds) {
                    return .concatenate(.send(.tick), .send(action))
                }
                state.fixedDuration = duration
                state.isHeartRateMode = false
                fallthrough

            case .startButtonTapped:
                if action == .startButtonTapped && state.isResting { return .none }
                let replacingRest = state.isResting
                let startedAt = date.now
                state.status = .resting(startedAt: startedAt)
                state.elapsed = .zero
                state.recoverySetNumber = state.setNumber
                state.recovery = HeartRateRecovery(
                    targetBPM: state.targetBPM,
                    samples: state.latestHeartRate.map { [$0] } ?? []
                )
                if state.isHeartRateMode, state.recovery?.isRecovered == true {
                    return finishRest(&state)
                }
                let notification = prepareRestEndNotification(
                    for: state.mode, startedAt: startedAt, replacingRest: replacingRest
                )
                if case .lockScreenPreset = action {
                    // Intent는 알림 예약까지만 기다린 후 별도로 화면 타이머를 재개한다.
                    return .merge(.cancel(id: CancelID.timer), notification)
                }
                return .merge(runTimer(), notification)

            case .stopButtonTapped:
                guard state.isResting else { return .none }
                state.status = .waiting
                state.elapsed = .zero
                leaveHeartRateModeIfDisconnected(&state)
                return .merge(
                    .cancel(id: CancelID.timer),
                    .cancel(id: CancelID.notification),
                    .run { [restNotification] _ in await restNotification.cancelRestEnd() }
                )

            case .resume, .tick, .skipRest:
                guard case let .resting(startedAt) = state.status else { return .none }
                // 재실행하거나 백그라운드에서 돌아와도 시작 시각을 기준으로 계산한다.
                state.elapsed = .seconds(max(0, Int(date.now.timeIntervalSince(startedAt))))
                if action == .skipRest {
                    return .merge(
                        finishRest(&state),
                        .cancel(id: CancelID.notification),
                        .run { [restNotification] _ in await restNotification.cancelRestEnd() }
                    )
                }
                if state.remaining == .zero { return finishRest(&state) }
                // 재실행 시 기존에 예약한 시스템 알림은 그대로 둔다.
                return action == .resume ? runTimer() : .none

            case let .watchConnectionChanged(connection):
                state.watchConnection = connection
                if connection == .disconnected {
                    // 끊기기 전 값으로 BPM 휴식이 바로 끝나지 않도록 지운다.
                    state.latestHeartRate = nil
                }
                if connection == .disconnected, state.isHeartRateMode, !state.isResting {
                    state.isHeartRateMode = false
                    prepareNextRest(&state)
                }
                return .none

            case let .heartRateReceived(sample):
                state.latestHeartRate = sample
                guard state.isResting else { return .none }
                state.recovery?.record(sample)
                guard state.isHeartRateMode, state.recovery?.isRecovered == true else { return .none }
                return .merge(finishRest(&state), notifyRestEndNow())
            }
        }
    }

    private func runTimer() -> Effect<Action> {
        .run { [clock] send in
            for await _ in clock.timer(interval: .seconds(1)) {
                await send(.tick)
            }
        }
        .cancellable(id: CancelID.timer, cancelInFlight: true)
    }

    /// 끝난 휴식의 시간이 새 설정의 화면에 남지 않도록, 휴식 완료 상태를 대기로 되돌린다.
    /// 회복 기록은 최근 휴식 카드에 계속 보여 주려고 남긴다.
    private func prepareNextRest(_ state: inout State) {
        guard state.status == .finished else { return }
        state.status = .waiting
        state.elapsed = .zero
    }

    /// 휴식 중에 연결이 끊겼다면, 휴식이 끝난 뒤 고를 수 없는 BPM 모드에 머물지 않게 한다.
    private func leaveHeartRateModeIfDisconnected(_ state: inout State) {
        if state.watchConnection == .disconnected {
            state.isHeartRateMode = false
        }
    }

    private func finishRest(_ state: inout State) -> Effect<Action> {
        state.status = .finished
        state.setNumber += 1
        leaveHeartRateModeIfDisconnected(&state)
        return .cancel(id: CancelID.timer)
    }

    /// 휴식을 시작할 때 알림 권한을 받는다. 고정 시간 휴식이면 끝나는 시각에 알림을 예약해
    /// 앱이 백그라운드여도 알린다. BPM 휴식은 끝나는 시점을 미리 알 수 없어서 권한만 받아 두고,
    /// 끝날 때 notifyRestEndNow로 바로 알린다.
    private func prepareRestEndNotification(
        for mode: RestMode, startedAt: Date, replacingRest: Bool
    ) -> Effect<Action> {
        .run { [restNotification, date] _ in
            // 효과 취소만으로는 시스템에 이미 등록한 이전 알림이 없어지지 않는다.
            try Task.checkCancellation()
            if replacingRest {
                await restNotification.cancelRestEnd()
                try Task.checkCancellation()
            }
            guard try await restNotification.requestAuthorization() else {
                notificationLog.notice("알림 권한이 없어 예약하지 않음")
                return
            }
            guard case let .fixed(duration) = mode else { return }
            let endsAt = startedAt.addingTimeInterval(duration.timeInterval)
            // 권한 창이 떠 있는 동안 정지했으면 예약하지 않는다.
            try Task.checkCancellation()
            // 권한 창에 응답하는 동안 흐른 시간을 빼서 화면 타이머와 같은 시각에 울리게 한다.
            let remaining = endsAt.timeIntervalSince(date.now)
            guard remaining > 0 else {
                notificationLog.notice("권한 확인 중 휴식 종료 시각이 지나 예약하지 않음")
                return
            }
            try await restNotification.scheduleRestEnd(after: .seconds(remaining))
        } catch: { error, _ in
            if error is CancellationError { return }
            notificationLog.error("권한 확인 또는 알림 예약 실패: \(String(describing: error), privacy: .private) 코드=\((error as NSError).code)")
        }
        .cancellable(id: CancelID.notification, cancelInFlight: true)
    }

    /// BPM 휴식이 끝나면 바로 알린다. 앱이 백그라운드에서 Watch 심박수를 받는 동안 끝나도 알 수 있다.
    private func notifyRestEndNow() -> Effect<Action> {
        .run { [restNotification] _ in
            try await restNotification.notifyRestEnd()
        } catch: { error, _ in
            notificationLog.error("즉시 알림 실패 코드=\((error as NSError).code)")
        }
    }
}

private extension Duration {
    var timeInterval: TimeInterval {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}
