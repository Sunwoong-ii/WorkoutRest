import ComposableArchitecture
import SwiftUI

public struct WatchSessionView: View {
    let store: StoreOf<WatchSessionFeature>

    public init(store: StoreOf<WatchSessionFeature>) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(.red)
                Text(store.latestHeartRate.map { String($0.bpm) } ?? "--")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                Text("BPM")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("watchSession.heartRate")

            Text(store.statusText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("watchSession.status")

            Button(store.status == .measuring ? "측정 종료" : "측정 시작") {
                store.send(store.status == .measuring ? .endButtonTapped : .startButtonTapped)
            }
            .buttonStyle(.borderedProminent)
            .tint(store.status == .measuring ? .red : .green)
            .disabled(store.status == .starting)
            .accessibilityIdentifier("watchSession.startEnd")
        }
        .alert(
            "운동 세션을 시작하지 못했어요",
            isPresented: Binding(
                get: { store.isShowingError },
                set: { isPresented in
                    if !isPresented { store.send(.errorDismissed) }
                }
            )
        ) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("건강 앱에서 심박수 접근을 허용했는지 확인해 주세요.")
        }
    }
}

extension WatchSessionFeature.State {
    var statusText: String {
        switch status {
        case .idle: "측정 대기"
        case .starting: "시작하는 중…"
        case .measuring: "iPhone에 심박수 보내는 중"
        }
    }
}

#Preview {
    WatchSessionView(
        store: Store(initialState: WatchSessionFeature.State()) {
            WatchSessionFeature()
        }
    )
}
