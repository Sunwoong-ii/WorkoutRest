import Domain
import Testing

struct RestModeTests {
    @Test
    func 고정_시간_프리셋은_30초부터_3분30초까지_30초_간격이다() {
        // Given / When
        let presets = RestMode.fixedPresets

        // Then
        #expect(presets == [30, 60, 90, 120, 150, 180, 210].map { Duration.seconds($0) })
    }
}
