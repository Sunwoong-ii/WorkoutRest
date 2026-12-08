import Domain
import Foundation

/// 운동 세션 미러링으로 Watch에서 iPhone에 보내는 심박수 데이터의 형식.
/// Watch 쪽(보내기)과 iPhone 쪽(받기) 구현이 같은 형식을 쓰도록 한곳에 둔다.
struct HeartRatePayload: Codable, Equatable {
    let bpm: Int
    let measuredAt: Date

    init(_ sample: HeartRateSample) {
        bpm = sample.bpm
        measuredAt = sample.date
    }

    var sample: HeartRateSample {
        HeartRateSample(bpm: bpm, date: measuredAt)
    }

    static func encode(_ samples: [HeartRateSample]) throws -> Foundation.Data {
        try JSONEncoder().encode(samples.map(HeartRatePayload.init))
    }

    static func decode(_ data: Foundation.Data) throws -> [HeartRateSample] {
        try JSONDecoder().decode([HeartRatePayload].self, from: data).map(\.sample)
    }
}
