import ComposableArchitecture
import Domain
import SwiftUI

public struct RestTimerView: View {
    @Bindable var store: StoreOf<RestTimerFeature>
    @ScaledMetric(relativeTo: .largeTitle) private var timeFontSize: CGFloat = 76

    public init(store: StoreOf<RestTimerFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                timerCard
                if store.watchConnection == .connected {
                    RecoveryCard(recovery: store.recovery, badge: store.recoveryBadge)
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .sensoryFeedback(.success, trigger: store.setNumber)
        .task { await store.send(.task).finish() }
    }

    private var timerCard: some View {
        VStack(alignment: .leading, spacing: 28) {
            header
            timer
            if store.watchConnection == .connected {
                Divider()
                HeartRateSection(bpm: store.latestHeartRate?.bpm)
            }
            RestModeGrid(store: store)
            startRow
        }
        .padding(24)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("운동휴식")
                .font(.title2.bold())
            Text("\(store.setNumber)세트")
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color(.tertiarySystemFill), in: .capsule)
                .accessibilityIdentifier("restTimer.setNumber")
            Spacer()
            WatchConnectionBadge(connection: store.watchConnection)
        }
    }

    private var timer: some View {
        VStack(spacing: 12) {
            Text(store.timeCaption)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(store.displayedTime.formatted(.time(pattern: .minuteSecond(padMinuteToLength: 2))))
                .font(.system(size: timeFontSize, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel(store.displayedTime.koreanText)
                .accessibilityIdentifier("restTimer.time")
            statusLabel
        }
        .frame(maxWidth: .infinity)
    }

    private var statusLabel: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(store.isResting ? Color.green : Color.secondary)
                .frame(width: 6, height: 6)
            Text(store.statusText)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(.tertiarySystemFill), in: .capsule)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("restTimer.status")
    }

    private var startRow: some View {
        HStack(spacing: 12) {
            if store.isHeartRateMode {
                targetBPMMenu
            }
            Button {
                store.send(store.isResting ? .stopButtonTapped : .startButtonTapped)
            } label: {
                Text(store.isResting ? "휴식 종료" : "휴식 시작")
                    .font(.headline)
                    .foregroundStyle(Color(.systemBackground))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(Color.primary, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("restTimer.startStop")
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

// MARK: - 화면 표시용 값

extension RestTimerFeature.State {
    /// 큰 시간 위의 설명.
    var timeCaption: String {
        isHeartRateMode ? "경과 시간 (BPM 도달 시 완료)" : "남은 시간 (\(fixedDuration.koreanText) 설정)"
    }

    /// 고정 시간은 남은 시간, BPM 모드는 지난 시간.
    var displayedTime: Duration {
        remaining ?? elapsed
    }

    /// 회복 추이 카드 오른쪽 위 칩.
    var recoveryBadge: String {
        if isHeartRateMode { return "목표: \(targetBPM) BPM 이하" }
        return recoverySetNumber.map { "\($0)세트 후" } ?? "\(setNumber)세트"
    }

    var statusText: String {
        switch status {
        case .waiting:
            guard watchConnection == .connected else { return "휴식 대기 중" }
            return isHeartRateMode ? "휴식 대기 중 (BPM 모드)" : "휴식 대기 중 (고정 시간 모드)"
        case .resting:
            return "휴식 중"
        case .finished:
            return "휴식 완료 · 다음 세트를 시작하세요"
        }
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

#Preview("Watch 연결됨 · BPM 모드") {
    RestTimerView(
        store: Store(
            initialState: RestTimerFeature.State(isHeartRateMode: true, setNumber: 3, watchConnection: .connected)
        ) {
            RestTimerFeature()
        }
    )
}

#Preview("Watch 미연결") {
    RestTimerView(
        store: Store(initialState: RestTimerFeature.State(setNumber: 3)) {
            RestTimerFeature()
        } withDependencies: {
            $0.watchHeartRate.connectionUpdates = {
                AsyncStream {
                    $0.yield(.disconnected)
                    $0.finish()
                }
            }
            $0.watchHeartRate.heartRates = { AsyncStream { $0.finish() } }
        }
    )
}
