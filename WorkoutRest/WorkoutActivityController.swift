import ActivityKit
import Domain
import Foundation
import OSLog

@MainActor
final class WorkoutActivityController {
    private typealias Session = Activity<WorkoutActivityAttributes>
    private let logger = Logger(subsystem: "com.woong.WorkoutRest", category: "LiveActivity")
    private var pending: Task<Void, Never>?

    // 이전 휴식의 비동기 업데이트가 새 휴식이나 운동 종료를 덮어쓰지 않게 직렬화한다.
    @discardableResult
    func sync(_ journal: WorkoutJournal) -> Task<Void, Never> {
        let previous = pending
        let next = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            await self.apply(journal)
        }
        pending = next
        return next
    }

    private func apply(_ journal: WorkoutJournal) async {
        let start = journal.workoutStartedAt ?? journal.restingSince
        var current: Session?
        for activity in Session.activities {
            if activity.attributes.startedAt == start, current == nil {
                current = activity
            } else {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
        guard let start else { return }
        let seconds = journal.presetSeconds ?? RestMode.fixedPresets.map { Int($0.components.seconds) }
        let state = WorkoutActivityAttributes.ContentState(
            restStart: journal.restingSince, seconds: journal.fixedSeconds, setNumber: journal.rests.count + 1,
            presetSeconds: seconds, setTypeTitle: journal.currentSetType.title,
            nextSetTypeID: journal.currentSetType.next.rawValue
        )
        let content = ActivityContent(state: state, staleDate: state.rest?.upperBound)
        if let current {
            if current.content.state != state { await current.update(content) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            do {
                _ = try Session.request(attributes: .init(startedAt: start, tracksWorkout: journal.workoutStartedAt != nil), content: content)
            } catch {
                logger.error("실시간 현황 시작 실패: \(error.localizedDescription)")
            }
        }
    }
}
