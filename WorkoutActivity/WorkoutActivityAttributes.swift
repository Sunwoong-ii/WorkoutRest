import ActivityKit
import Foundation

nonisolated struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let rest: ClosedRange<Date>?
        let setNumber: Int
        let presetSeconds: [Int]?
        // 이전 버전에서 시작한 실시간 현황은 working만 가지고 있다.
        private let working: Bool?
        private let typeTitle: String?
        private let nextType: String?
        var setTypeTitle: String { typeTitle ?? (working == true ? "본세트" : "웜업") }
        var nextSetTypeID: String { nextType ?? (working == true ? "unclassified" : "working") }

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
            presetSeconds: [Int]? = nil, setTypeTitle: String? = nil, nextSetTypeID: String? = nil
        ) {
            working = nil
            typeTitle = setTypeTitle
            nextType = nextSetTypeID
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
