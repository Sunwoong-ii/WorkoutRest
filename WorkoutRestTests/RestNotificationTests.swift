import Foundation
import Testing
import UserNotifications
@testable import WorkoutRest

struct RestNotificationTests {
    @Test
    func 알림에_사용하는_기본_앱_아이콘이_빌드에_포함된다() throws {
        let bundle = Bundle.main
        let icons = try #require(bundle.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let primary = try #require(icons["CFBundlePrimaryIcon"] as? [String: Any])
        #expect(primary["CFBundleIconName"] as? String == "AppIcon")
        let files = try #require(primary["CFBundleIconFiles"] as? [String])
        let images = bundle.urls(forResourcesWithExtension: "png", subdirectory: nil) ?? []
        #expect(files.contains { name in
            images.contains { $0.lastPathComponent.hasPrefix(name) }
        })
    }

    @Test
    func 앱을_보고_있어도_휴식_종료_배너와_알림센터_표시를_요청한다() {
        let options = RestNotificationDelegate.presentation(for: "rest-end")
        #expect(options == [.banner, .list, .sound])
        #expect(RestNotificationDelegate.presentation(for: "other").isEmpty)
    }
}
