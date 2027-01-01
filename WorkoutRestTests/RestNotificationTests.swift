import Testing
import UserNotifications
@testable import WorkoutRest

struct RestNotificationTests {
    @Test
    func 앱을_보고_있어도_휴식_종료_배너와_알림센터_표시를_요청한다() {
        let options = RestNotificationDelegate.presentation(for: "rest-end")
        #expect(options == [.banner, .list, .sound])
        #expect(RestNotificationDelegate.presentation(for: "other").isEmpty)
    }
}
