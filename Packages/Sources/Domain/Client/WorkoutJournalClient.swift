import Dependencies
import DependenciesMacros

@DependencyClient
public struct WorkoutJournalClient: Sendable {
    public var load: @Sendable () throws -> WorkoutJournal
    public var save: @Sendable (WorkoutJournal) throws -> Void
}

extension WorkoutJournalClient: TestDependencyKey {
    public static let testValue = WorkoutJournalClient()
    public static let previewValue = WorkoutJournalClient(load: { WorkoutJournal() }, save: { _ in })
}

extension DependencyValues {
    public var workoutJournal: WorkoutJournalClient {
        get { self[WorkoutJournalClient.self] }
        set { self[WorkoutJournalClient.self] = newValue }
    }
}
