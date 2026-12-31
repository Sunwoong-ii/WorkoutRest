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
    func sync(_ journal: WorkoutJournal) {
        let previous = pending
        pending = Task { [weak self] in
            await previous?.value
            await self?.apply(journal)
        }
    }

    private func apply(_ journal: WorkoutJournal) async {
        let start = journal.workoutStartedAt ?? journal.rests.first?.startedAt ?? journal.restingSince
        var current: Session?
        for activity in Session.activities {
            if activity.attributes.startedAt == start, current == nil {
                current = activity
            } else {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
        guard let start, let restStart = journal.restingSince else {
            await current?.end(nil, dismissalPolicy: .immediate)
            return
        }
        let end = restStart.addingTimeInterval(Double(journal.fixedSeconds))
        let state = WorkoutActivityAttributes.ContentState(restStart: restStart, seconds: journal.fixedSeconds)
        let content = ActivityContent(state: state, staleDate: end)
        if let current {
            if current.content.state != state { await current.update(content) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled, end > Date.now {
            do {
                _ = try Session.request(attributes: .init(startedAt: start), content: content)
            } catch {
                logger.error("실시간 현황 시작 실패: \(error.localizedDescription)")
            }
        }
    }
}
