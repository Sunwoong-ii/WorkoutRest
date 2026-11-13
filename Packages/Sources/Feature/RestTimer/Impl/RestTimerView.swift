import ComposableArchitecture
import SwiftUI

public struct RestTimerView: View {
    let store: StoreOf<RestTimerFeature>

    public init(store: StoreOf<RestTimerFeature>) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 24) {
            Text(store.restDuration.formatted(.time(pattern: .minuteSecond)))
                .font(.largeTitle)
                .monospacedDigit()
                .accessibilityIdentifier("restTimer.restDuration")

            HStack {
                ForEach(Self.presets, id: \.self) { duration in
                    Button(duration.formatted(.time(pattern: .minuteSecond))) {
                        store.send(.restDurationSelected(duration))
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("restTimer.preset.\(duration.components.seconds)")
                }
            }
        }
        .padding()
    }

    private static let presets: [Duration] = [.seconds(30), .seconds(60), .seconds(90)]
}

#Preview {
    RestTimerView(
        store: Store(initialState: RestTimerFeature.State()) {
            RestTimerFeature()
        }
    )
}
