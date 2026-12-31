import ActivityKit
import Foundation

nonisolated struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let rest: ClosedRange<Date>?

        init(restStart: Date?, seconds: Int) {
            if let restStart, seconds > 0 {
                rest = restStart...restStart.addingTimeInterval(Double(seconds))
            } else {
                rest = nil
            }
        }
    }

    let startedAt: Date
}
