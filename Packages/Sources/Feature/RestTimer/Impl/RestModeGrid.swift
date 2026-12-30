import ComposableArchitecture
import Domain
import SwiftUI

struct RestModeGrid: View {
    let store: StoreOf<RestTimerFeature>
    @State private var showsSettings = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("휴식 시작")
                .font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: typeSize.isAccessibilitySize ? 2 : 4), spacing: 10) {
                ForEach(store.presets, id: \.self) { duration in
                    Button {
                        store.send(.presetTapped(duration))
                    } label: {
                        Text(duration.formatted(.time(pattern: .minuteSecond)))
                            .monospacedDigit()
                    }
                    .buttonStyle(TimeButtonStyle(selected: !store.isHeartRateMode && store.fixedDuration == duration))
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
