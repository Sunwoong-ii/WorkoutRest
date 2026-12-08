@testable import Data
import Domain
import Foundation
import Testing

struct HeartRatePayloadTests {
    @Test
    func 심박수를_인코딩한_뒤_디코딩하면_같은_심박수가_나온다() throws {
        // Given
        let samples = [
            HeartRateSample(bpm: 156, date: Date(timeIntervalSince1970: 0)),
            HeartRateSample(bpm: 128, date: Date(timeIntervalSince1970: 60)),
        ]

        // When
        let decoded = try HeartRatePayload.decode(HeartRatePayload.encode(samples))

        // Then
        #expect(decoded == samples)
    }

    @Test
    func 형식이_다른_데이터는_디코딩하지_않는다() {
        // Given
        let unknown = Foundation.Data("not a payload".utf8)

        // When / Then
        #expect(throws: (any Error).self) {
            try HeartRatePayload.decode(unknown)
        }
    }
}
