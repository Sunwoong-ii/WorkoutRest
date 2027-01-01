import ComposableArchitecture
import Domain
import Foundation

@Reducer
public struct WorkoutFeature {
    @ObservableState
    public struct State: Equatable {
        public var timer = RestTimerFeature.State()
        public var journal = WorkoutJournal()
        var loaded = false
        var storageUnavailable = false
        public var storageError = false

        public init() {}

        var hasWorkout: Bool { journal.workoutStartedAt != nil || !journal.rests.isEmpty }

        mutating func clearWorkout() {
            journal.selectedSetType = nil
            journal.workoutStartedAt = nil
            journal.restingSince = nil
            journal.originalRestStart = nil
            journal.rests = []
            timer.setNumber = 1
            timer.elapsed = .zero
            timer.status = .waiting
            timer.recovery = nil
            timer.recoverySetNumber = nil
        }
    }

    public enum Action: Equatable {
        case task
        case timer(RestTimerFeature.Action)
        case endWorkout(String, memo: String = "")
        case selectSetType(WorkoutSetType, setNumber: Int)
        case discardWorkout
        case deleteWorkout(UUID)
        case dismissError
    }

    @Dependency(\.workoutJournal) private var storage
    @Dependency(\.date.now) private var now
    @Dependency(\.uuid) private var uuid

    public init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.timer, action: \.timer) {
            RestTimerFeature()
        }
        Reduce { state, action in
            switch action {
            case .task:
                guard !state.loaded else { return .none }
                state.loaded = true
                do {
                    state.journal = try storage.load()
                } catch {
                    // 읽지 못한 기록을 빈 값으로 덮어쓰지 않는다.
                    state.storageUnavailable = true
                    state.storageError = true
                }
                if let seconds = state.journal.presetSeconds,
                   seconds.count == RestMode.fixedPresets.count,
                   Set(seconds).count == seconds.count,
                   seconds.allSatisfy({ (1..<3600).contains($0) }) {
                    state.timer.presets = seconds.sorted().map { .seconds($0) }
                }
                state.timer.fixedDuration = .seconds(state.journal.fixedSeconds)
                state.timer.setNumber = state.journal.rests.count + 1
                if let start = state.journal.restingSince {
                    state.timer.status = .resting(startedAt: start)
                    return .send(.timer(.resume))
                }
                return .none

            case let .selectSetType(type, setNumber):
                // 잠금화면이 먼저 다음 세트를 표시한 경우 이전 유형으로 휴식을 확정한다.
                if case let .resting(start) = state.timer.status,
                   !state.timer.isHeartRateMode,
                   now.timeIntervalSince(start) >= Double(state.timer.fixedDuration.components.seconds) {
                    guard setNumber == state.timer.setNumber + 1 else { return .none }
                    return .concatenate(.send(.timer(.tick)), .send(action))
                }
                guard state.timer.setNumber == setNumber,
                      state.journal.currentSetType != type else { return .none }
                state.journal.selectedSetType = type

            case .timer(.editPreset), .timer(.resetPresets):
                let seconds = state.timer.presets.map { Int($0.components.seconds) }
                let custom = state.timer.presets == RestMode.fixedPresets ? nil : seconds
                guard state.journal.presetSeconds != custom else { return .none }
                state.journal.presetSeconds = custom

            case let .timer(timerAction):
                let previous = state.journal
                state.journal.fixedSeconds = Int(state.timer.fixedDuration.components.seconds)
                switch state.timer.status {
                case let .resting(startedAt):
                    switch timerAction {
                    case .presetTapped, .lockScreenPreset, .startButtonTapped:
                        if let previousStart = previous.restingSince, previousStart != startedAt {
                            state.journal.originalRestStart = previous.originalRestStart ?? previousStart
                        }
                        if !state.hasWorkout { state.journal.workoutStartedAt = startedAt }
                    default:
                        break
                    }
                    // 워치가 없는 상태로 재실행할 때 BPM 휴식을 고정 시간으로 복구하지 않는다.
                    state.journal.restingSince = state.timer.isHeartRateMode ? nil : startedAt
                case .waiting:
                    state.journal.restingSince = nil
                    state.journal.originalRestStart = nil
                case .finished:
                    // 타이머가 다음 세트로 넘어간 뒤에도 완료 상태로 다시 액션을 받을 수 있다.
                    let completedSets = state.timer.setNumber - 1
                    if completedSets > state.journal.rests.count {
                        let elapsed = max(0, Int(state.timer.elapsed.components.seconds))
                        let seconds = state.timer.isHeartRateMode ? elapsed : min(elapsed, state.journal.fixedSeconds)
                        let start = state.journal.restingSince ?? now.addingTimeInterval(-Double(seconds))
                        let original = state.journal.originalRestStart ?? start
                        let priorSeconds = max(0, Int(start.timeIntervalSince(original)))
                        state.journal.rests.append(RestRecord(
                            startedAt: original, seconds: priorSeconds + seconds, setType: previous.currentSetType
                        ))
                    }
                    state.journal.restingSince = nil
                    state.journal.originalRestStart = nil
                }
                guard state.journal != previous else { return .none }

            case let .endWorkout(name, memo):
                guard !state.timer.isResting, !state.journal.rests.isEmpty else { return .none }
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                let note = memo.trimmingCharacters(in: .whitespacesAndNewlines)
                let record = WorkoutRecord(
                    id: uuid(),
                    name: trimmed.isEmpty ? "운동" : trimmed,
                    endedAt: now,
                    rests: state.journal.rests,
                    startedAt: state.journal.workoutStartedAt,
                    memo: note.isEmpty ? nil : note
                )
                state.journal.history.insert(record, at: 0)
                state.clearWorkout()

            case .discardWorkout:
                guard !state.timer.isResting, state.hasWorkout else { return .none }
                state.clearWorkout()

            case let .deleteWorkout(id):
                state.journal.history.removeAll { $0.id == id }

            case .dismissError:
                state.storageError = false
                return .none
            }

            guard !state.storageUnavailable else { return .none }
            do {
                try storage.save(state.journal)
            } catch {
                state.storageError = true
            }
            return .none
        }
    }
}
