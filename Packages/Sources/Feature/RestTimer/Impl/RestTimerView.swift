import ComposableArchitecture
import Domain
import SwiftUI

public struct RestTimerView: View {
    let store: StoreOf<RestTimerFeature>

    public init(store: StoreOf<RestTimerFeature>) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 24) {
            Text("\(store.setNumber)세트")
                .font(.headline)
                .accessibilityIdentifier("restTimer.setNumber")

            Text(store.watchConnection == .connected ? "Watch 연결됨" : "Watch 미연결")
                .accessibilityIdentifier("restTimer.watchConnection")

            if let bpm = store.latestHeartRate?.bpm {
                Text("\(bpm) BPM")
                    .accessibilityIdentifier("restTimer.currentBPM")
            }

            Text((store.remaining ?? store.elapsed).formatted(.time(pattern: .minuteSecond)))
                .font(.largeTitle)
                .monospacedDigit()
                .accessibilityIdentifier("restTimer.time")

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4)) {
                ForEach(RestMode.fixedPresets, id: \.self) { duration in
                    Button(duration.formatted(.time(pattern: .minuteSecond))) {
                        store.send(.fixedDurationTapped(duration))
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.isResting)
                    .accessibilityIdentifier("restTimer.preset.\(duration.components.seconds)")
                }
                Button("BPM") {
                    store.send(.heartRateModeTapped)
                }
                .buttonStyle(.bordered)
                .disabled(store.isResting || store.watchConnection == .disconnected)
                .accessibilityIdentifier("restTimer.heartRateMode")
            }

            Button(store.isResting ? "정지" : "휴식 시작") {
                store.send(store.isResting ? .stopButtonTapped : .startButtonTapped)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("restTimer.startStop")
        }
        .padding()
        .task { await store.send(.task).finish() }
    }
}

#Preview {
    RestTimerView(
        store: Store(initialState: RestTimerFeature.State()) {
            RestTimerFeature()
        }
    )
}
