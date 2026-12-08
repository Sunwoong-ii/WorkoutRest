import Foundation

/// 한 시점에 잰 심박수.
public struct HeartRateSample: Equatable, Sendable {
    public let bpm: Int
    public let date: Date

    public init(bpm: Int, date: Date) {
        self.bpm = bpm
        self.date = date
    }
}
