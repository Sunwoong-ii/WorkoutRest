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
