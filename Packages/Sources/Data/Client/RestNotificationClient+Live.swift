import Dependencies
import Domain
import UserNotifications

extension RestNotificationClient: DependencyKey {
    public static let liveValue = RestNotificationClient(
        requestAuthorization: {
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                return true
            case .notDetermined:
                return try await center.requestAuthorization(options: [.alert, .sound])
            default:
                return false
            }
        },
        scheduleRestEnd: { after in
            // 시간 간격 트리거는 0초 이하를 받지 않는다.
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(after.timeInterval, 1), repeats: false)
            let request = UNNotificationRequest(identifier: restEndIdentifier, content: restEndContent(), trigger: trigger)
            try await UNUserNotificationCenter.current().add(request)
        },
        cancelRestEnd: {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [restEndIdentifier])
        },
        notifyRestEnd: {
            // 트리거가 없으면 바로 보낸다.
            let request = UNNotificationRequest(identifier: restEndIdentifier, content: restEndContent(), trigger: nil)
            try await UNUserNotificationCenter.current().add(request)
        }
    )
}

private func restEndContent() -> UNMutableNotificationContent {
    let content = UNMutableNotificationContent()
    content.title = "휴식 끝"
    content.body = "다음 세트를 시작하세요."
    #if os(iOS)
    if Bundle.main.url(forResource: "RestEnd", withExtension: "wav") != nil {
        content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: "RestEnd.wav"))
    } else {
        content.sound = .default
    }
    #else
    content.sound = .default
    #endif
    return content
}

private let restEndIdentifier = "rest-end"

private extension Duration {
    var timeInterval: TimeInterval {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}
