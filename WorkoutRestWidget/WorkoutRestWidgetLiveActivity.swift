import ActivityKit
import SwiftUI
import WidgetKit

struct WorkoutRestWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            let rest = context.isStale ? nil : context.state.rest
            let number = context.state.visibleSet(isStale: context.isStale)
            VStack(spacing: 10) {
                HStack {
                    Label("\(number)세트", systemImage: "dumbbell.fill")
                        .font(.headline)
                        .fixedSize()
                    Spacer()
                    if let rest {
                        RestCountdown(interval: rest).font(.title.bold())
                    } else {
                        Text("운동 중").font(.headline)
                    }
                }
                if let rest {
                    ProgressView(timerInterval: rest, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                        .tint(.blue)
                }
                if context.attributes.tracksWorkout {
                    HStack {
                        Text("총 운동시간").fixedSize()
                        Spacer()
                        Text(context.attributes.startedAt, style: .timer)
                            .monospacedDigit()
                            .multilineTextAlignment(.trailing)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
            .padding()
        } dynamicIsland: { _ in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) { Text("휴식 타이머") }
            } compactLeading: {
                Image(systemName: "dumbbell.fill")
            } compactTrailing: {
                Image(systemName: "timer")
            } minimal: {
                Image(systemName: "timer")
            }
        }
    }
}
