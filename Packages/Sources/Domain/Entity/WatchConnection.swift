/// Apple Watch와 연결된 상태.
public enum WatchConnection: Equatable, Sendable {
    /// 심박수를 받을 수 있다.
    case connected
    /// Watch가 없거나 앱이 실행 중이 아니어서 심박수를 받을 수 없다.
    case disconnected
}
