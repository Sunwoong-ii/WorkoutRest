import ComposableArchitecture
import Domain
import SwiftUI

struct RestModeGrid: View {
    let store: StoreOf<RestTimerFeature>
    let setTypeButton: SetTypeButton?
    @State private var showsSettings = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text("휴식 시작").font(.headline)
                setTypeButton
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: typeSize.isAccessibilitySize ? 2 : 4), spacing: 10) {
                ForEach(store.presets, id: \.self) { duration in
                    Button {
                        store.send(.presetTapped(duration))
                    } label: {
                        Text(duration.formatted(.time(pattern: .minuteSecond)))
                            .monospacedDigit()
                    }
                    .buttonStyle(TimeButtonStyle(selected: false))
                    .accessibilityLabel(duration.koreanText)
                    .accessibilityIdentifier("restTimer.preset.\(duration.components.seconds)")
                }
                Button {
                    showsSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(TimeButtonStyle(selected: false))
                .accessibilityLabel("설정")
                .accessibilityIdentifier("restTimer.settings")
            }
            if WorkoutOptions.watchEnabled {
                Button {
                    store.send(.heartRateModeTapped)
                } label: {
                    Label("BPM 모드", systemImage: "heart.fill")
                }
                .buttonStyle(TimeButtonStyle(selected: store.isHeartRateMode))
                .disabled(store.watchConnection != .connected)
                .accessibilityIdentifier("restTimer.heartRateMode")
            }
        }
        .sheet(isPresented: $showsSettings) {
            RestSettingsView(store: store)
        }
    }
}

struct SetTypeButton: View {
    let title: String
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 6) {
                Text("현재 - \(title)")
                Image(systemName: "arrow.left.arrow.right")
                    .accessibilityHidden(true)
            }
            .font(.subheadline.bold())
            .foregroundStyle(Color.workoutBlue)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.workoutBlue.opacity(0.1), in: .capsule)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("현재 세트 유형")
        .accessibilityValue(title)
        .accessibilityHint("웜업, 본세트, 미구분 순으로 전환합니다")
        .accessibilityIdentifier("workout.setType")
    }
}

private struct TimeButtonStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.semibold))
            .minimumScaleFactor(0.75)
            .lineLimit(1)
            .foregroundStyle(selected ? Color.workoutBlue : .primary)
            .frame(maxWidth: .infinity, minHeight: 68)
            .background(selected ? Color.workoutBlue.opacity(0.11) : Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 16).stroke(Color.workoutBlue, lineWidth: 1.5)
                }
            }
            .opacity(configuration.isPressed ? 0.6 : 1)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
