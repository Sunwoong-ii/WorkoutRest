import Dependencies
import DependenciesMacros
import Foundation

/// Apple Watch에서 연결 상태와 심박수를 받는 계약. 실제 구현은 Data에 있다.
@DependencyClient
public struct WatchHeartRateClient: Sendable {
    /// 연결 상태 변화. 구독하면 현재 상태부터 보낸다.
    public var connectionUpdates: @Sendable () -> AsyncStream<WatchConnection> = { AsyncStream { $0.finish() } }
    /// Watch가 잰 심박수.
    public var heartRates: @Sendable () -> AsyncStream<HeartRateSample> = { AsyncStream { $0.finish() } }
}

extension WatchHeartRateClient: TestDependencyKey {
    public static let testValue = WatchHeartRateClient()

    public static let previewValue = WatchHeartRateClient(
        connectionUpdates: {
            AsyncStream {
                $0.yield(.connected)
                $0.finish()
            }
        },
        heartRates: {
            AsyncStream {
                $0.yield(HeartRateSample(bpm: 128, date: Date()))
                $0.finish()
            }
        }
    )
}

extension DependencyValues {
    public var watchHeartRate: WatchHeartRateClient {
        get { self[WatchHeartRateClient.self] }
        set { self[WatchHeartRateClient.self] = newValue }
    }
}
