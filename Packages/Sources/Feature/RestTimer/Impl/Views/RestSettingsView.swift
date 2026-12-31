import ComposableArchitecture
import Domain
import SwiftUI

struct RestSettingsView: View {
    let store: StoreOf<RestTimerFeature>
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsReset = false
    @State private var selection: Duration?

    var body: some View {
        NavigationStack {
            List {
                Section("휴식 시간") {
                    ForEach(store.presets, id: \.self) { duration in
                        Button {
                            selection = duration
                        } label: {
                            HStack {
                                Text(duration.koreanText).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "pencil")
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("restSettings.edit.\(duration.components.seconds)")
                    }
                }
                Section {
                    Button("기본값으로 초기화", role: .destructive) {
                        confirmsReset = true
                    }
                    .accessibilityIdentifier("restSettings.reset")
                }
            }
            .alert("휴식 시간을 초기화할까요?", isPresented: $confirmsReset) {
                Button("취소", role: .cancel) {}
                    .accessibilityIdentifier("restSettings.cancelReset")
                Button("초기화", role: .destructive) { store.send(.resetPresets) }
                    .accessibilityIdentifier("restSettings.confirmReset")
            } message: {
                Text("시간 버튼 7개를 기본값으로 되돌립니다. 운동 기록은 그대로 유지됩니다.")
            }
            .navigationTitle("설정")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") { dismiss() }
                        .accessibilityIdentifier("restSettings.done")
                }
            }
            .navigationDestination(item: $selection) { duration in
                DurationPicker(seconds: Int(duration.components.seconds),
                               occupied: Set(store.presets).subtracting([duration])) { seconds in
                    store.send(.editPreset(duration, seconds: seconds))
                }
                .navigationBarBackButtonHidden()
            }
        }
    }
}

private struct DurationPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int
    @State private var seconds: Int
    let occupied: Set<Duration>
    let apply: (Int) -> Void

    init(seconds: Int, occupied: Set<Duration>, apply: @escaping (Int) -> Void) {
        _minutes = State(initialValue: seconds / 60)
        _seconds = State(initialValue: seconds % 60)
        self.occupied = occupied
        self.apply = apply
    }

    private var total: Int { minutes * 60 + seconds }

    var body: some View {
        let duplicate = occupied.contains(.seconds(total))
        Group {
            VStack {
                if duplicate {
                    Text("이미 등록된 시간이에요").foregroundStyle(.red)
                }
                HStack {
                    Picker("분", selection: $minutes) {
                        ForEach(0..<60, id: \.self) { Text("\($0)분") }
                    }
                    Picker("초", selection: $seconds) {
                        ForEach(0..<60, id: \.self) { Text("\($0)초") }
                    }
                }
                .pickerStyle(.wheel)
            }
            .navigationTitle("휴식 시간 설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                        .accessibilityIdentifier("restSettings.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        apply(total)
                        dismiss()
                    }
                    .disabled(total == 0 || duplicate)
                    .accessibilityIdentifier("restTimer.applyTime")
                }
            }
        }
    }
}

#Preview {
    RestSettingsView(store: Store(initialState: RestTimerFeature.State()) { RestTimerFeature() })
}
