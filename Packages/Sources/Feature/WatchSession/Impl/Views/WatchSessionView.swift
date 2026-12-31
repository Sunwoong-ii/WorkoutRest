import ComposableArchitecture
import SwiftUI
import Domain

public struct WatchSessionView: View {
    let store: StoreOf<WatchSessionFeature>

    public init(store: StoreOf<WatchSessionFeature>) {
        self.store = store
    }

    public var body: some View {
        if WorkoutOptions.watchEnabled {
            measurement
        } else {
            Label("iPhone에서 운동 휴식을 이용해 주세요.", systemImage: "iphone")
                .multilineTextAlignment(.center)
        }
    }

    private var measurement: some View {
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
            store.error?.title ?? "",
            isPresented: Binding(
                get: { store.error != nil },
                set: { isPresented in
                    if !isPresented { store.send(.errorDismissed) }
                }
            )
        ) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(store.error?.message ?? "")
        }
    }
}

extension WatchSessionFeature.SessionError {
    var title: String {
        switch self {
        case .couldNotStart: "측정을 시작하지 못했어요"
        case .interrupted: "측정이 끊겼어요"
        }
    }

    var message: String {
        switch self {
        case .couldNotStart: "건강 앱의 심박수 권한과 iPhone 연결을 확인한 뒤 다시 시작해 주세요."
        case .interrupted: "운동 세션이 끝났거나 iPhone과 연결이 끊겼어요. 다시 시작해 주세요."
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
