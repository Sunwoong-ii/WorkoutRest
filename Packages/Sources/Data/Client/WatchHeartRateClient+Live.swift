import Dependencies
import Domain
import Foundation

extension WatchHeartRateClient: DependencyKey {
    /// 아직 Watch 앱이 없어서 항상 미연결이고 심박수도 오지 않는다.
    /// Watch 앱을 붙일 때 WatchConnectivity·HealthKit 구현으로 바꾼다.
    public static let liveValue = WatchHeartRateClient(
        connectionUpdates: {
            AsyncStream {
                $0.yield(.disconnected)
                $0.finish()
            }
        },
        heartRates: {
            AsyncStream { $0.finish() }
        }
    )
}

#if DEBUG
extension WatchHeartRateClient {
    /// Watch 앱 없이 연결 상태 화면을 확인하기 위한 시뮬레이션.
    /// 1초마다 심박수를 보내고, 156 BPM에서 시작해 150초 동안 회복한 뒤 다시 반복한다.
    public static let simulated = WatchHeartRateClient(
        connectionUpdates: {
            AsyncStream {
                $0.yield(.connected)
                $0.finish()
            }
        },
        heartRates: {
            AsyncStream { continuation in
                let task = Task {
                    var elapsedSeconds = 0
                    while !Task.isCancelled {
                        continuation.yield(HeartRateSample(bpm: simulatedBPM(at: elapsedSeconds), date: Date()))
                        do {
                            try await Task.sleep(for: .seconds(1))
                        } catch {
                            break // 구독이 끝나 취소됐다
                        }
                        elapsedSeconds += 1
                    }
                    continuation.finish()
                }
                continuation.onTermination = { _ in task.cancel() }
            }
        }
    )

    /// 세트 직후 156 BPM에서 안정 심박 100 BPM으로 지수적으로 내려가는 곡선. 150초 주기로 반복한다.
    static func simulatedBPM(at elapsedSeconds: Int) -> Int {
        let secondsInCycle = Double(elapsedSeconds % 150)
        return Int((100 + 56 * exp(-secondsInCycle / 50)).rounded())
    }
}
#endif
