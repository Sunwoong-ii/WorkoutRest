import Dependencies
import DependenciesMacros

/// 휴식이 끝났음을 로컬 알림으로 알리는 계약. 실제 구현은 Data에 있다.
@DependencyClient
public struct RestNotificationClient: Sendable {
    public static let identifier = "rest-end"

    /// 알림 권한을 요청한다. 허용되면 true.
    public var requestAuthorization: @Sendable () async throws -> Bool
    /// `after` 뒤에 휴식 종료 알림을 예약한다. 이미 예약된 알림은 바꾼다.
    public var scheduleRestEnd: @Sendable (_ after: Duration) async throws -> Void
    /// 예약한 휴식 종료 알림을 취소한다.
    public var cancelRestEnd: @Sendable () async -> Void
    /// 지금 바로 휴식 종료 알림을 보낸다. 끝나는 시점을 미리 모르는 BPM 휴식에 쓴다.
    public var notifyRestEnd: @Sendable () async throws -> Void
}

extension RestNotificationClient: TestDependencyKey {
    public static let testValue = RestNotificationClient()

    public static let previewValue = RestNotificationClient(
        requestAuthorization: { true },
        scheduleRestEnd: { _ in },
        cancelRestEnd: {},
        notifyRestEnd: {}
    )
}

extension DependencyValues {
    public var restNotification: RestNotificationClient {
        get { self[RestNotificationClient.self] }
        set { self[RestNotificationClient.self] = newValue }
    }
}
