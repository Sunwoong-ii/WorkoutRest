import ComposableArchitecture
import RestTimerFeatureImpl
import Testing

@MainActor
struct RestTimerFeatureTests {
    @Test
    func 휴식시간을_고르면_고른_시간으로_바뀐다() async {
        // Given
        let store = TestStore(initialState: RestTimerFeature.State(restDuration: .seconds(90))) {
            RestTimerFeature()
        }

        // When / Then
        await store.send(.restDurationSelected(.seconds(60))) {
            $0.restDuration = .seconds(60)
        }
    }
}
