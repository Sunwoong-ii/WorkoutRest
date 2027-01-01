import ComposableArchitecture
import Domain
import SwiftUI

public struct WorkoutView: View {
    let store: StoreOf<WorkoutFeature>
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var launchFinished = false
    @State private var expanding = false
    @State private var showsHistory = false
    @State private var showsSummary = false

    public init(store: StoreOf<WorkoutFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Image(systemName: "dumbbell.fill")
                        .foregroundStyle(Color.workoutBlue)
                        .accessibilityHidden(true)
                    Text("휴식 타이머").font(.title2.bold())
                    Spacer()
                    Button {
                        showsHistory = true
                    } label: {
                        Label("기록", systemImage: "clock.arrow.circlepath")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(Color(.secondarySystemGroupedBackground), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("workout.history")
                }
                WorkoutClock(startedAt: store.journal.workoutStartedAt)
                let type = store.journal.currentSetType
                RestTimerView(
                    store: store.scope(state: \.timer, action: \.timer),
                    setTypeButton: SetTypeButton(title: type.title) {
                        store.send(.selectSetType(type.next, setNumber: store.timer.setNumber))
                    }
                )
                if store.hasWorkout {
                    VStack(spacing: 14) {
                        HStack {
                            Text("이번 운동").font(.headline)
                            Spacer()
                            if !store.timer.isResting {
                                Button("운동 종료") { showsSummary = true }
                                    .font(.body.weight(.semibold))
                                    .frame(minHeight: 44)
                                    .accessibilityIdentifier("workout.end")
                            }
                        }
                        RestList(rests: store.journal.rests)
                    }
                }
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .background(Color(.systemGroupedBackground))
        .overlayPreferenceValue(TimerDialBounds.self) { anchor in
            if !launchFinished, !reduceMotion, let anchor {
                GeometryReader { proxy in
                    launchOverlay(size: proxy.size, dial: proxy[anchor])
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .onAppear {
            store.send(.task)
            if reduceMotion || store.hasWorkout || store.timer.isResting || store.storageError {
                launchFinished = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { launchFinished = true }
            if phase == .active && store.timer.isResting { store.send(.timer(.tick)) }
        }
        .sheet(isPresented: $showsHistory) { WorkoutHistory(store: store) }
        .sheet(isPresented: $showsSummary) {
            WorkoutSummary(rests: store.journal.rests, discard: { store.send(.discardWorkout) }) { name, memo in
                store.send(.endWorkout(name, memo: memo))
            }
        }
        .alert("운동 기록을 저장할 수 없어요", isPresented: Binding(
            get: { store.storageError },
            set: { if !$0 { store.send(.dismissError) } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("앱을 닫으면 이번 기록이 사라질 수 있어요.")
        }
    }
    private func launchOverlay(size: CGSize, dial: CGRect) -> some View {
        // 스토리보드는 안전 영역 중앙에 120pt 로고를 배치하고, 링은 이미지 폭의 약 80%를 차지한다.
        let side = expanding ? min(dial.width, 150) : 120
        return ZStack {
            Color.white.ignoresSafeArea()
                .opacity(expanding ? 0 : 1)
                .animation(.easeInOut(duration: 0.28).delay(0.27), value: expanding)
            Image("LaunchLogo")
                .resizable()
                .frame(width: side, height: side)
                .position(x: expanding ? dial.midX : size.width / 2,
                          y: expanding ? dial.midY : size.height / 2)
                .animation(.easeInOut(duration: 0.48), value: expanding)
                .opacity(expanding ? 0 : 1)
                .animation(.easeOut(duration: 0.2).delay(0.3), value: expanding)
        }
        .task {
            guard !expanding else { return }
            withAnimation(.linear(duration: 0.55)) {
                expanding = true
            } completion: {
                launchFinished = true
            }
        }
    }
}

private struct WorkoutClock: View {
    let startedAt: Date?

    var body: some View {
        WorkoutTimeRow {
            if let startedAt {
                TimelineView(.periodic(from: startedAt, by: 1)) { context in
                    let elapsed = Duration.seconds(max(0, Int(context.date.timeIntervalSince(startedAt))))
                    Text(elapsed.formatted(.time(pattern: .hourMinuteSecond(padHourToLength: 2))))
                }
            } else {
                Text("00:00:00")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("workout.elapsed")
    }
}

private struct WorkoutTimeRow<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("총 운동시간").font(.headline)
            content().font(.title3.bold().monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }
}

private struct WorkoutSummary: View {
    let rests: [RestRecord]
    let discard: () -> Void
    @State private var confirmingDiscard = false
    let save: (String, String) -> Void
    @State private var memo = ""
    @State private var name = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    TextField("운동 이름 (선택)", text: $name)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("workout.name")
                    TextField("메모 (선택)", text: $memo, axis: .vertical)
                        .lineLimit(3...8)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("workout.memo")
                    if !rests.isEmpty { RestList(rests: rests) }
                    Button("기록 없이 종료", role: .destructive) {
                        confirmingDiscard = true
                    }
                    .accessibilityIdentifier("workout.discard")
                    .alert("기록 없이 운동을 종료할까요?", isPresented: $confirmingDiscard) {
                        Button("취소", role: .cancel) {}
                        Button("기록 없이 종료", role: .destructive) {
                            discard()
                            dismiss()
                        }
                        .accessibilityIdentifier("workout.confirmDiscard")
                    } message: {
                        Text("이번 운동의 시간과 세트 정보가 사라집니다.")
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("운동 종료")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("계속하기") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        dismiss()
                        save(name, memo)
                    }
                    .disabled(rests.isEmpty)
                    .accessibilityIdentifier("workout.save")
                }
            }
        }
    }
}

private extension WorkoutRecord {
    var workoutTimeText: String? {
        guard let startedAt else { return nil }
        let elapsed = Duration.seconds(max(0, Int(endedAt.timeIntervalSince(startedAt))))
        return elapsed.formatted(.time(pattern: .hourMinuteSecond(padHourToLength: 2)))
    }

    var historySummary: String {
        let sets = "\(rests.count)세트"
        guard let workoutTimeText else { return sets }
        return "\(sets) · 총 운동시간 \(workoutTimeText)"
    }
}

private struct WorkoutHistory: View {
    @State private var selectedDay: Date?
    let store: StoreOf<WorkoutFeature>
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            let records = WorkoutDate.records(store.journal.history, on: selectedDay)
            List {
                WorkoutCalendar(history: store.journal.history, selection: $selectedDay)
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                Section {
                    if records.isEmpty {
                        Text(selectedDay == nil ? "아직 운동 기록이 없어요" : "이날은 운동 기록이 없어요")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(records) { record in
                        NavigationLink {
                            WorkoutDetail(record: record) {
                                store.send(.deleteWorkout(record.id))
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(record.name).font(.headline)
                                Text(record.displayDate.formatted(WorkoutDate.dateTime))
                                    .font(.subheadline).foregroundStyle(.secondary)
                                Text(record.historySummary)
                                    .font(.subheadline.weight(.medium))
                            }
                            .padding(.vertical, 6)
                        }
                        .accessibilityIdentifier("workout.record.\(record.id)")
                    }
                } header: {
                    HStack {
                        Text(selectedDay == nil ? "전체 운동 기록" : "선택한 날짜의 운동")
                        Spacer()
                        Button("전체보기") { selectedDay = nil }
                            .disabled(selectedDay == nil)
                            .accessibilityIdentifier("calendar.all")
                    }
                }
            }
            .navigationTitle("운동 기록")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }.accessibilityIdentifier("workout.closeHistory")
                }
            }
        }
    }
}

private struct WorkoutDetail: View {
    let record: WorkoutRecord
    let delete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(record.displayDate.formatted(WorkoutDate.dateTime))
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                WorkoutDetailSummary(record: record)
                if let memo = record.memo {
                    Divider()
                    VStack(alignment: .leading, spacing: 8) {
                        Text("메모").font(.headline)
                        Text(memo).textSelection(.enabled)
                    }
                }
                if !record.rests.isEmpty {
                    RestList(rests: record.rests, showsSummary: false)
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(record.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("기록 삭제", systemImage: "trash", role: .destructive) { confirming = true }
                    .accessibilityIdentifier("workout.delete")
            }
        }
        .alert("운동 기록을 삭제할까요?", isPresented: $confirming) {
            Button("삭제", role: .destructive) {
                dismiss()
                delete()
            }
            .accessibilityIdentifier("workout.confirmDelete")
            Button("취소", role: .cancel) {}
        }
    }
}

private extension Array where Element == RestRecord {
    var total: Duration { .seconds(reduce(0) { $0 + $1.seconds }) }
}

private struct WorkoutDetailSummary: View {
    let record: WorkoutRecord

    var body: some View {
        let counts = record.setCounts
        VStack(alignment: .leading, spacing: 12) {
            summaryRow {
                if let time = record.workoutTimeText {
                    WorkoutTimeRow { Text(time) }
                }
            } detail: {
                Text("총 휴식 \(record.rests.total.koreanText)")
            }
            summaryRow {
                Text("총 \(record.rests.count)세트")
                    .font(.title3.bold())
            } detail: {
                Text("본세트 \(counts[.working, default: 0]) · 웜업 \(counts[.warmup, default: 0]) · 미구분 \(counts[.unclassified, default: 0])")
            }
        }
    }

    private func summaryRow<Metric: View, Detail: View>(
        @ViewBuilder metric: () -> Metric, @ViewBuilder detail: () -> Detail
    ) -> some View {
        let main = metric().foregroundStyle(Color.workoutBlue)
        let info = detail().font(.subheadline).foregroundStyle(.secondary)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                main
                info
            }
            VStack(alignment: .leading, spacing: 4) {
                main
                info
            }
        }
    }
}

private struct RestSummary: View {
    let rests: [RestRecord]

    var body: some View {
        HStack {
            Text("\(rests.count)세트 완료")
            Spacer()
            Text("총 휴식 \(rests.total.koreanText)")
        }
        .font(.subheadline.bold())
        .foregroundStyle(Color.workoutBlue)
    }
}

private struct RestList: View {
    let rests: [RestRecord]
    var showsSummary = true

    var body: some View {
        VStack(spacing: 16) {
            if showsSummary {
                RestSummary(rests: rests)
            }
            ForEach(rests.enumerated().reversed(), id: \.element.startedAt) { index, rest in
                if showsSummary || index != rests.count - 1 {
                    Divider()
                }
                HStack {
                    Text("\(index + 1)세트")
                    Text(rest.effectiveSetType.title)
                        .font(.caption.bold())
                        .foregroundStyle(rest.effectiveSetType == .unclassified ? Color.secondary : Color.workoutBlue)
                    Text(rest.startedAt.formatted(WorkoutDate.time))
                        .font(.footnote).foregroundStyle(.secondary)
                    Spacer()
                    Text("휴식시간")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(Duration.seconds(rest.seconds).formatted(.time(pattern: .minuteSecond)))
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
    }
}

#Preview {
    WorkoutView(store: Store(initialState: WorkoutFeature.State()) { WorkoutFeature() })
}
