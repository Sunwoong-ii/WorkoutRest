import ActivityKit
import SwiftUI
import WidgetKit

struct WorkoutRestWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            VStack(spacing: 12) {
                HStack {
                    Label("휴식 타이머", systemImage: "dumbbell.fill")
                        .font(.headline)
                    Spacer()
                    if let rest = context.state.rest {
                        RestCountdown(interval: rest).font(.title.bold())
                    }
                }
                if let rest = context.state.rest {
                    ProgressView(timerInterval: rest, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                        .tint(.blue)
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
