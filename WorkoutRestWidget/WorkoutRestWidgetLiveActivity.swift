import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct WorkoutRestWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            let now = Date.now
            let rest = context.state.activeRest(at: now)
            let number = context.state.visibleSet(at: now)
            let type = context.state.setTypeTitle
            // 휴식 중 159pt = 헤더 32 + 진행 막대 4 + 간격 14 + 버튼 두 줄 95 + 여백 14
            VStack(spacing: 5) {
                HStack(spacing: 6) {
                    Button(intent: SetTypeIntent(
                        workout: context.attributes.startedAt,
                        setNumber: number,
                        typeID: context.state.nextSetTypeID
                    )) {
                        HStack(spacing: 3) {
                            Text(type).font(.subheadline.bold())
                            Image(systemName: "arrow.left.arrow.right").font(.caption2.bold())
                        }
                        .padding(.horizontal, 9)
                        .frame(height: 32)
                        .foregroundStyle(.white)
                        .background(.blue, in: .capsule)
                        .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("현재 \(type), 세트 유형 전환")
                    .accessibilityIdentifier("liveActivity.setType")
                    Text("\(number)세트")
                        .font(.subheadline.bold())
                    if context.attributes.tracksWorkout {
                        Text("총 운동시간").font(.caption2)
                        Text(context.attributes.startedAt, style: .timer)
                            .font(.caption.monospacedDigit())
                            .frame(width: 65, alignment: .leading)
                    }
                    Spacer(minLength: 0)
                    if let rest {
                        RestCountdown(interval: rest)
                            .font(.system(size: 27, weight: .bold, design: .rounded))
                            .frame(width: 84)
                            .layoutPriority(1)
                    } else {
                        Text("운동 중").font(.subheadline.bold())
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 32)
                if let rest {
                    ProgressView(timerInterval: rest, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                        .tint(.blue)
                        .frame(height: 4)
                        .padding(.bottom, 4)
                }
                if let presets = context.state.presetSeconds {
                    RestPresetButtons(
                        workout: context.attributes.startedAt,
                        seconds: presets,
                        restStart: rest?.lowerBound
                    )
                } else if let rest {
                    NextSetButton(start: rest.lowerBound)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, rest == nil ? 9 : 7)
            .activityBackgroundTint(Color(white: 0.16).opacity(0.8))
        } dynamicIsland: { context in
            let now = Date.now
            let rest = context.state.activeRest(at: now)
            let number = context.state.visibleSet(at: now)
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
                        if let rest {
                            NextSetButton(start: rest.lowerBound)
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
                    Text(timerInterval: rest, countsDown: true, showsHours: false)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.cyan)
                        .id(rest)
                } else {
                    Image(systemName: "dumbbell.fill")
                }
            }
            .keylineTint(.cyan)
        }
    }
}

private struct NextSetButton: View {
    let start: Date

    var body: some View {
        Button(intent: NextSetIntent(start: start)) {
            Label("다음 세트로", systemImage: "forward.end.fill")
                .font(.subheadline.bold())
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.borderedProminent)
        .tint(.blue)
        .accessibilityIdentifier("liveActivity.nextSet")
    }
}

private struct RestPresetButtons: View {
    let workout: Date
    let seconds: [Int]
    let restStart: Date?

    var body: some View {
        Grid(horizontalSpacing: 7, verticalSpacing: 7) {
            GridRow { buttons(seconds.prefix(4)) }
            GridRow {
                buttons(seconds.dropFirst(4).prefix(3))
                if let restStart {
                    Button(intent: NextSetIntent(start: restStart)) {
                        actionLabel("다음세트")
                    }
                    .accessibilityLabel("다음 세트로")
                    .accessibilityIdentifier("liveActivity.nextSet")
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func actionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .foregroundStyle(.white)
            .background(.blue, in: .capsule)
            .padding(1)
            .contentShape(.capsule)
    }

    private func buttons(_ values: ArraySlice<Int>) -> some View {
        ForEach(values, id: \.self) { value in
            Button(intent: RestPresetIntent(workout: workout, seconds: value)) {
                Text(Duration.seconds(value).formatted(.time(pattern: .minuteSecond)))
                    .font(.system(size: 19, weight: .bold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .foregroundStyle(.white)
                    .background(Color(red: 0.35, green: 0.40, blue: 0.47).opacity(0.68), in: .capsule)
                    .padding(1)
                    .contentShape(.capsule)
            }
            .accessibilityLabel("\(value)초 휴식 시작")
            .accessibilityIdentifier("liveActivity.preset.\(value)")
        }
    }
}
