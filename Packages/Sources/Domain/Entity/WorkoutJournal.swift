import Foundation

public enum WorkoutOptions {
    /// iPhone 화면, 심박수 구독, 미러링과 Watch 측정 화면을 함께 전환한다.
    public static let watchEnabled = false
}

public enum WorkoutSetType: String, Codable, Sendable {
    case warmup
    case working
}

public struct RestRecord: Codable, Equatable, Sendable {
    public let startedAt: Date
    public let seconds: Int

    public let setType: WorkoutSetType?

    public init(startedAt: Date, seconds: Int, setType: WorkoutSetType? = nil) {
        self.setType = setType
        self.startedAt = startedAt
        self.seconds = seconds
    }
}

public struct WorkoutRecord: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let startedAt: Date?
    public let memo: String?
    public let endedAt: Date
    public let rests: [RestRecord]

    public init(
        id: UUID, name: String, endedAt: Date, rests: [RestRecord],
        startedAt: Date? = nil, memo: String? = nil
    ) {
        self.id = id
        self.name = name
        self.startedAt = startedAt
        self.memo = memo
        self.endedAt = endedAt
        self.rests = rests
    }
}

/// 진행 중인 휴식은 시작 시각으로 복구한다. 매초 파일을 다시 쓰지 않는다.
public struct WorkoutJournal: Codable, Equatable, Sendable {
    // 기존 기록에는 이 키가 없다. nil이면 기본 시간 목록을 사용한다.
    public var presetSeconds: [Int]?
    public var fixedSeconds = 90
    public var selectedSetType: WorkoutSetType?
    public var currentSetType: WorkoutSetType { selectedSetType ?? .warmup }
    public var workoutStartedAt: Date?
    public var restingSince: Date?
    /// 시간을 다시 선택해도 실제로 쉰 시간은 같은 세트에 합산한다.
    public var originalRestStart: Date?
    public var rests: [RestRecord] = []
    public var history: [WorkoutRecord] = []

    public init() {}
}
