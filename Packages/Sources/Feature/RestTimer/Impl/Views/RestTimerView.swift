import ComposableArchitecture
import Domain
import SwiftUI

extension Color {
    static let workoutBlue = Color(red: 0.16, green: 0.36, blue: 0.92)
}

struct TimerDialBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

public struct RestTimerView: View {
    @Bindable var store: StoreOf<RestTimerFeature>
    @ScaledMetric(relativeTo: .largeTitle) private var timeSize: CGFloat = 72
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let setTypeButton: SetTypeButton?

    public init(store: StoreOf<RestTimerFeature>) {
        self.init(store: store, setTypeButton: nil)
    }

    init(store: StoreOf<RestTimerFeature>, setTypeButton: SetTypeButton?) {
        self.setTypeButton = setTypeButton
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 24) {
            if WorkoutOptions.watchEnabled {
                WatchConnectionBadge(connection: store.watchConnection)
                if store.watchConnection == .connected {
                    HeartRateSection(bpm: store.latestHeartRate?.bpm)
                }
            }
            dial
            if !store.isResting || !store.isHeartRateMode {
                RestModeGrid(store: store, setTypeButton: setTypeButton)
            }
            if !store.isResting && store.isHeartRateMode { targetBPMMenu }
            if store.isResting || (WorkoutOptions.watchEnabled && store.isHeartRateMode) {
                controls
            }
            if WorkoutOptions.watchEnabled && store.watchConnection == .connected {
                RecoveryCard(recovery: store.recovery, badge: store.recoveryBadge)
            }
        }
        .sensoryFeedback(.success, trigger: store.status) { _, next in next == .finished }
        .task { await store.send(.task).finish() }
    }

    private var progress: Double {
        if store.status == .finished { return 0 }
        guard let remaining = store.remaining else { return 1 }
        return min(1, Double(remaining.components.seconds) / max(1, Double(store.fixedDuration.components.seconds)))
    }

    private var dial: some View {
        ZStack {
            Circle().fill(Color(.secondarySystemGroupedBackground))
            Circle().stroke(Color.workoutBlue.opacity(0.12), lineWidth: 10)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.workoutBlue, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .linear(duration: 0.25), value: progress)
            VStack(spacing: 12) {
                Text("\(store.setNumber)세트")
                    .font(.headline.bold())
                    .foregroundStyle(Color.workoutBlue)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 6)
                    .background(Color.workoutBlue.opacity(0.10), in: .capsule)
                    .accessibilityIdentifier("restTimer.setNumber")
                Text(store.displayedTime.formatted(.time(pattern: .minuteSecond(padMinuteToLength: 2))))
                    .font(.system(size: timeSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                    .accessibilityLabel(store.displayedTime.koreanText)
                    .accessibilityIdentifier("restTimer.time")
                if store.isResting && store.isHeartRateMode {
                    Text("목표 \(store.targetBPM) BPM 이하")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("restTimer.status")
                }
            }
            .padding(.horizontal, 20)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 300)
        .anchorPreference(key: TimerDialBounds.self, value: .bounds) { $0 }
        .padding(.vertical, 8)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Button {
                store.send(store.isResting ? .skipRest : .startButtonTapped)
            } label: {
                Label(store.isResting ? "다음 세트로" : "휴식 시작", systemImage: store.isResting ? "forward.end.fill" : "play.fill")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity, minHeight: 62)
                    .foregroundStyle(.white)
                    .background(Color.workoutBlue, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("restTimer.startStop")
            if store.isResting {
                Button("휴식 취소") { store.send(.stopButtonTapped) }
                    .frame(minHeight: 44)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("restTimer.cancel")
            }
        }
    }

    private var targetBPMMenu: some View {
        Menu {
            Picker("목표 BPM", selection: $store.targetBPM.sending(\.targetBPMChanged)) {
                ForEach(Array(stride(from: 80, through: 160, by: 5)), id: \.self) { bpm in
                    Text("\(bpm) BPM").tag(bpm)
                }
            }
        } label: {
            HStack(spacing: 10) {
                Text("목표 BPM")
                    .foregroundStyle(.secondary)
                Text("\(store.targetBPM)")
                    .font(.headline)
                    .foregroundStyle(.primary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
            .background(Color(.tertiarySystemFill), in: .capsule)
        }
        // Menu는 라벨을 강조색으로 칠해서, 시안처럼 글자색을 기본색 계열로 되돌린다.
        .tint(.primary)
        .disabled(store.isResting)
        .accessibilityIdentifier("restTimer.targetBPM")
    }
}

/// 헤더 오른쪽의 Watch 연결 상태 표시.
private struct WatchConnectionBadge: View {
    let connection: WatchConnection

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: connection == .connected ? "applewatch" : "applewatch.slash")
                .foregroundStyle(connection == .connected ? Color.green : Color.secondary)
            Text(connection == .connected ? "Watch 연결됨" : "Watch 미연결")
                .foregroundStyle(connection == .connected ? Color.primary : Color.secondary)
        }
        .font(.subheadline.weight(.medium))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .overlay(Capsule().stroke(Color(.separator)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("restTimer.watchConnection")
    }
}

extension RestTimerFeature.State {
    /// 고정 시간은 남은 시간, BPM 모드는 지난 시간.
    var displayedTime: Duration {
        isResting ? (remaining ?? elapsed) : .zero
    }

    /// 회복 추이 카드 오른쪽 위 칩.
    var recoveryBadge: String {
        if isHeartRateMode { return "목표: \(targetBPM) BPM 이하" }
        return recoverySetNumber.map { "\($0)세트 후" } ?? "\(setNumber)세트"
    }
}

extension Duration {
    /// "1분 30초", "30초", "2분"처럼 읽는 형태.
    var koreanText: String {
        let totalSeconds = Int(components.seconds)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        switch (minutes, seconds) {
        case (0, _): return "\(seconds)초"
        case (_, 0): return "\(minutes)분"
        default: return "\(minutes)분 \(seconds)초"
        }
    }
}
