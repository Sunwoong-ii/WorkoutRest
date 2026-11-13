import ComposableArchitecture
import Domain
import SwiftUI

/// 휴식 방식 선택. Watch가 연결되면 4열 칩, 미연결이면 2열 큰 버튼으로 보인다.
struct RestModeGrid: View {
    let store: StoreOf<RestTimerFeature>

    private var isCompact: Bool {
        store.watchConnection == .connected
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("휴식 방식 선택")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("시간 터치로 즉시 변경")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: isCompact ? 4 : 2),
                spacing: 10
            ) {
                ForEach(RestMode.fixedPresets, id: \.self) { duration in
                    presetButton(duration)
                }
                heartRateButton
            }
            .disabled(store.isResting)
        }
    }

    private func presetButton(_ duration: Duration) -> some View {
        let isSelected = !store.isHeartRateMode && store.fixedDuration == duration
        return Button {
            store.send(.fixedDurationTapped(duration))
        } label: {
            Text(duration.formatted(.time(pattern: .minuteSecond)))
                .font(isCompact ? .body.weight(.semibold) : .title2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(isSelected ? Color(.systemBackground) : Color.primary)
                .frame(maxWidth: .infinity, minHeight: isCompact ? 48 : 80)
                .background(isSelected ? Color.primary : Color(.tertiarySystemFill), in: cellShape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(duration.koreanText)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("restTimer.preset.\(duration.components.seconds)")
    }

    private var heartRateButton: some View {
        let isAvailable = store.watchConnection == .connected
        return Button {
            store.send(.heartRateModeTapped)
        } label: {
            Label("BPM", systemImage: "heart.fill")
                .font(isCompact ? .subheadline.weight(.bold) : .title2.weight(.semibold))
                .foregroundStyle(isAvailable ? Color(.systemBackground) : Color(.tertiaryLabel))
                .frame(maxWidth: .infinity, minHeight: isCompact ? 48 : 80)
                .background(isAvailable ? Color.primary : Color.clear, in: cellShape)
                .overlay {
                    if !isAvailable {
                        cellShape.stroke(Color(.separator), style: StrokeStyle(lineWidth: 1, dash: [4]))
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
        .accessibilityLabel("BPM 모드")
        .accessibilityAddTraits(store.isHeartRateMode ? .isSelected : [])
        .accessibilityIdentifier("restTimer.heartRateMode")
    }

    private var cellShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: isCompact ? 24 : 20)
    }
}
