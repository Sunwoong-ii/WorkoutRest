import ComposableArchitecture
import Domain
import SwiftUI

struct RestModeGrid: View {
    let store: StoreOf<RestTimerFeature>
    @State private var showsPicker = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("휴식 시작")
                .font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: typeSize.isAccessibilitySize ? 2 : 4), spacing: 10) {
                ForEach(RestMode.fixedPresets, id: \.self) { duration in
                    Button {
                        store.send(.fixedDurationTapped(duration))
                    } label: {
                        Text(duration.formatted(.time(pattern: .minuteSecond)))
                            .monospacedDigit()
                    }
                    .buttonStyle(TimeButtonStyle(selected: !store.isHeartRateMode && store.fixedDuration == duration))
                    .accessibilityLabel(duration.koreanText)
                    .accessibilityIdentifier("restTimer.preset.\(duration.components.seconds)")
                }
                Button {
                    showsPicker = true
                } label: {
                    if customSelected {
                        Text(store.fixedDuration.formatted(.time(pattern: .minuteSecond)))
                    } else {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
                .buttonStyle(TimeButtonStyle(selected: customSelected))
                .accessibilityLabel(customSelected ? "직접 설정, \(store.fixedDuration.koreanText)" : "휴식 시간 직접 설정")
                .accessibilityIdentifier("restTimer.custom")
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
        .sheet(isPresented: $showsPicker) {
            DurationPicker(seconds: Int(store.fixedDuration.components.seconds)) { seconds in
                store.send(.fixedDurationTapped(.seconds(seconds)))
            }
            .presentationDetents([.height(340), .large])
        }
    }

    private var customSelected: Bool {
        !store.isHeartRateMode && !RestMode.fixedPresets.contains(store.fixedDuration)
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

private struct DurationPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int
    @State private var seconds: Int
    let apply: (Int) -> Void

    init(seconds: Int, apply: @escaping (Int) -> Void) {
        _minutes = State(initialValue: seconds / 60)
        _seconds = State(initialValue: seconds % 60)
        self.apply = apply
    }

    var body: some View {
        NavigationStack {
            HStack {
                Picker("분", selection: $minutes) {
                    ForEach(0..<60, id: \.self) { Text("\($0)분") }
                }
                Picker("초", selection: $seconds) {
                    ForEach(0..<60, id: \.self) { Text("\($0)초") }
                }
            }
            .pickerStyle(.wheel)
            .navigationTitle("휴식 시간 설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("적용") {
                        apply(minutes * 60 + seconds)
                        dismiss()
                    }
                    .disabled(minutes == 0 && seconds == 0)
                    .accessibilityIdentifier("restTimer.applyTime")
                }
            }
        }
    }
}
