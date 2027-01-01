import ActivityKit
import Foundation

nonisolated struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let rest: ClosedRange<Date>?
        let setNumber: Int
        let presetSeconds: [Int]?
        private let working: Bool?
        var isWorkingSet: Bool { working ?? false }

        func canSkip(id: String, now: Date) -> Bool {
            guard let rest, now >= rest.lowerBound, now < rest.upperBound else { return false }
            return NextSetIntent.identifier(for: rest.lowerBound) == id
        }

        // 이전 카운트다운의 만료 신호가 뒤늦게 와도 최신 종료 시각을 따른다.
        func activeRest(at now: Date) -> ClosedRange<Date>? {
            guard let rest, now < rest.upperBound else { return nil }
            return rest
        }

        func visibleSet(at now: Date) -> Int {
            setNumber + (rest != nil && activeRest(at: now) == nil ? 1 : 0)
        }

        init(
            restStart: Date?, seconds: Int, setNumber: Int = 1,
            presetSeconds: [Int]? = nil, isWorkingSet: Bool = false
        ) {
            working = isWorkingSet
            self.presetSeconds = presetSeconds
            self.setNumber = setNumber
            if let restStart, seconds > 0 {
                rest = restStart...restStart.addingTimeInterval(Double(seconds))
            } else {
                rest = nil
            }
        }
    }

    let startedAt: Date
    let tracksWorkout: Bool
}
