import Dependencies
import OSLog
import Domain
import UserNotifications

extension RestNotificationClient: DependencyKey {
    public static let liveValue = RestNotificationClient(
        requestAuthorization: {
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            notificationLog.notice("권한 상태=\(settings.authorizationStatus.rawValue) 배너=\(settings.alertSetting.rawValue) 소리=\(settings.soundSetting.rawValue) 알림센터=\(settings.notificationCenterSetting.rawValue)")
            #if os(iOS)
            notificationLog.notice("잠금화면=\(settings.lockScreenSetting.rawValue) 요약 배달=\(settings.scheduledDeliverySetting.rawValue)")
            #endif
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                return true
            case .notDetermined:
                let granted = try await center.requestAuthorization(options: [.alert, .sound])
                notificationLog.notice("최초 권한 요청 허용=\(granted)")
                return granted
            default:
                return false
            }
        },
        scheduleRestEnd: { after in
            // 시간 간격 트리거는 0초 이하를 받지 않는다.
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(after.timeInterval, 1), repeats: false)
            let request = UNNotificationRequest(identifier: restEndIdentifier, content: restEndContent(), trigger: trigger)
            let center = UNUserNotificationCenter.current()
            try Task.checkCancellation()
            try await center.add(request)
            let pending = await center.pendingNotificationRequests()
            let token = request.content.userInfo["event"] as? String ?? "-"
            if pending.contains(where: { $0.identifier == restEndIdentifier && $0.content.userInfo["event"] as? String == token }) {
                notificationLog.notice("예약 확인 id=\(token, privacy: .public) 남은 시간=\(after.timeInterval)초")
            } else if !Task.isCancelled {
                notificationLog.warning("예약 직후 대기 목록에 없음 id=\(token, privacy: .public) 남은 시간=\(after.timeInterval)초")
            }
        },
        cancelRestEnd: {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [restEndIdentifier])
            notificationLog.notice("휴식 종료 알림 예약 취소 요청")
        },
        notifyRestEnd: {
            // 트리거가 없으면 바로 보낸다.
            let request = UNNotificationRequest(identifier: restEndIdentifier, content: restEndContent(), trigger: nil)
            try await UNUserNotificationCenter.current().add(request)
            notificationLog.notice("즉시 알림 요청 완료")
        }
    )
}

private func restEndContent() -> UNMutableNotificationContent {
    let content = UNMutableNotificationContent()
    content.userInfo = ["event": UUID().uuidString]
    content.title = "휴식 끝"
    content.body = "다음 세트를 시작하세요."
    #if os(iOS)
    if Bundle.main.url(forResource: "RestEnd", withExtension: "wav") != nil {
        content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: "RestEnd.wav"))
    } else {
        notificationLog.warning("RestEnd.wav 누락으로 기본 알림음 사용")
        content.sound = .default
    }
    #else
    content.sound = .default
    #endif
    return content
}

private let restEndIdentifier = RestNotificationClient.identifier
private let notificationLog = Logger(subsystem: "com.woong.WorkoutRest", category: "RestNotification")

private extension Duration {
    var timeInterval: TimeInterval {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}
