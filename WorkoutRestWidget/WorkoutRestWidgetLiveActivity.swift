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
        } dynamicIsland: { context in
            let rest = context.isStale ? nil : context.state.rest
            let number = context.state.visibleSet(isStale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(number)세트", systemImage: "dumbbell.fill")
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let rest {
                        RestCountdown(interval: rest)
                            .font(.title2.bold())
                            .frame(width: 92)
                    } else {
                        Text("운동 중")
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        if let rest {
                            ProgressView(timerInterval: rest, countsDown: true) {
                                EmptyView()
                            } currentValueLabel: { EmptyView() }
                            .tint(.cyan)
                        }
                        if context.attributes.tracksWorkout {
                            HStack {
                                Text("총 운동시간").fixedSize()
                                Text(context.attributes.startedAt, style: .timer)
                                    .monospacedDigit()
                                    .multilineTextAlignment(.trailing)
                            }
                            .font(.subheadline)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: "dumbbell.fill").foregroundStyle(.cyan)
            } compactTrailing: {
                if let rest {
                    RestCountdown(interval: rest)
                        .font(.caption.bold())
                        .frame(width: 42)
                } else {
                    Text("\(number)세트").font(.caption.bold())
                }
            } minimal: {
                if let rest {
                    ProgressView(timerInterval: rest, countsDown: true) {
                        EmptyView()
                    } currentValueLabel: { EmptyView() }
                    .progressViewStyle(.circular)
                    .tint(.cyan)
                } else {
                    Image(systemName: "dumbbell.fill")
                }
            }
            .keylineTint(.cyan)
        }
    }
}
