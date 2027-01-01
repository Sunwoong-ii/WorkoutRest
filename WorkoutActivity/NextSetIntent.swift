import AppIntents
import Foundation

struct NextSetHandler: Sendable {
    let skip: @MainActor @Sendable (String) async -> Void
}

struct NextSetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "다음 세트로" }

    @Parameter(title: "휴식 시작 시각")
    var restID: String

    @Dependency private var handler: NextSetHandler

    init() {}

    init(start: Date) {
        restID = Self.identifier(for: start)
    }

    nonisolated static func identifier(for start: Date) -> String {
        String(start.timeIntervalSinceReferenceDate.bitPattern)
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        await handler.skip(restID)
        return .result()
    }
}

struct RestPresetHandler: Sendable {
    let start: @MainActor @Sendable (String, Int) async -> Void
}

struct RestPresetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "휴식 시간 선택" }

    @Parameter(title: "운동 시작 시각")
    var workoutID: String

    @Parameter(title: "휴식 시간(초)")
    var seconds: Int

    @Dependency private var handler: RestPresetHandler

    init() {}

    init(workout: Date, seconds: Int) {
        workoutID = NextSetIntent.identifier(for: workout)
        self.seconds = seconds
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        await handler.start(workoutID, seconds)
        return .result()
    }
}

struct SetTypeHandler: Sendable {
    let select: @MainActor @Sendable (String, Int, String) async -> Void
}

struct SetTypeIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "세트 유형 변경" }

    @Parameter(title: "운동 시작 시각")
    var workoutID: String

    @Parameter(title: "세트 번호")
    var setNumber: Int

    @Parameter(title: "변경할 세트 유형")
    var typeID: String

    @Dependency private var handler: SetTypeHandler

    init() {}

    init(workout: Date, setNumber: Int, typeID: String) {
        workoutID = NextSetIntent.identifier(for: workout)
        self.setNumber = setNumber
        self.typeID = typeID
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        await handler.select(workoutID, setNumber, typeID)
        return .result()
    }
}
