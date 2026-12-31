import ActivityKit
import Foundation

nonisolated struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let rest: ClosedRange<Date>?
        let setNumber: Int

        func visibleSet(isStale: Bool) -> Int {
            setNumber + (isStale && rest != nil ? 1 : 0)
        }

        init(restStart: Date?, seconds: Int, setNumber: Int = 1) {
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
