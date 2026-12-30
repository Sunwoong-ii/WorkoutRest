import Dependencies
import Domain
import Foundation

extension WorkoutJournalClient: DependencyKey {
    public static let liveValue = local { .standard }

    static func local(defaults: @escaping @Sendable () -> UserDefaults) -> Self {
        let key = "workoutRest.journal.v1"
        return Self(
            load: {
                guard let data = defaults().data(forKey: key) else { return WorkoutJournal() }
                return try JSONDecoder().decode(WorkoutJournal.self, from: data)
            },
            save: { journal in
                defaults().set(try JSONEncoder().encode(journal), forKey: key)
            }
        )
    }
}
