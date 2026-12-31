import Domain
import Foundation

enum WorkoutDate {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ko_KR")
        if let zone = TimeZone(identifier: "Asia/Seoul") ?? TimeZone(secondsFromGMT: 9 * 3600) {
            calendar.timeZone = zone
        }
        calendar.firstWeekday = 1
        return calendar
    }()

    static let time = Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "ko_KR"),
                                       calendar: calendar, timeZone: calendar.timeZone)
    static let dateTime = time.year().month(.wide).day().weekday(.wide)

    static func records(_ history: [WorkoutRecord], on day: Date?) -> [WorkoutRecord] {
        guard let day else { return history }
        return history.filter { calendar.isDate($0.displayDate, inSameDayAs: day) }
    }
}

extension WorkoutRecord {
    var displayDate: Date {
        startedAt ?? rests.first?.startedAt ?? endedAt
    }
}
