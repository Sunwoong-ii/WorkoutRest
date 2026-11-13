import Charts
import Domain
import SwiftUI

/// 가장 최근 휴식의 심박수 회복 추이. Watch가 연결됐을 때만 보인다.
struct RecoveryCard: View {
    let recovery: HeartRateRecovery?
    /// 오른쪽 위 칩 문구. 예: "목표: 115 BPM 이하", "3세트"
    let badge: String

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            if let recovery, let current = recovery.currentBPM {
                stats(recovery)
                RecoveryChart(recovery: recovery)
                HStack {
                    Spacer()
                    Text("현재 (\(current) BPM)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                }
            } else {
                Text("휴식을 시작하면 심박수 회복 추이가 여기에 보여요.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .padding(24)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("심박수 회복 추이")
                        .font(.headline)
                        .accessibilityIdentifier("restTimer.recoveryCard.title")
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                }
                Text("최근 세트 후 회복 속도")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(badge)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(.tertiarySystemFill), in: .capsule)
        }
    }

    private func stats(_ recovery: HeartRateRecovery) -> some View {
        HStack(spacing: 0) {
            stat("최고 심박", value: recovery.peakBPM.map(String.init) ?? "--", unit: "BPM", color: .red)
                .accessibilityIdentifier("restTimer.recovery.peak")
            Divider()
            stat("현재 심박", value: recovery.currentBPM.map(String.init) ?? "--", unit: "BPM", color: .primary)
                .accessibilityIdentifier("restTimer.recovery.current")
            Divider()
            Group {
                if recovery.isRecovered {
                    stat("목표까지", value: "도달", unit: nil, color: .green)
                } else {
                    stat("목표까지", value: recovery.bpmToTarget.map(String.init) ?? "--", unit: "BPM", color: .orange)
                }
            }
            .accessibilityIdentifier("restTimer.recovery.toTarget")
        }
        .padding(.vertical, 14)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(.separator)))
    }

    private func stat(_ title: String, value: String, unit: String?, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.title3.bold())
                    .monospacedDigit()
                    .foregroundStyle(color)
                if let unit {
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(color.opacity(0.7))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// 휴식 시작부터의 심박수 곡선과 목표선.
private struct RecoveryChart: View {
    let recovery: HeartRateRecovery

    private struct Point: Identifiable {
        /// 잰 시각. 샘플마다 달라서 식별자로 쓴다.
        let id: Date
        let seconds: Double
        let bpm: Int
    }

    private var points: [Point] {
        guard let start = recovery.samples.first?.date else { return [] }
        return recovery.samples.map { sample in
            Point(id: sample.date, seconds: sample.date.timeIntervalSince(start), bpm: sample.bpm)
        }
    }

    private var yDomain: ClosedRange<Int> {
        let bpms = recovery.samples.map(\.bpm) + [recovery.targetBPM]
        return (bpms.min() ?? 0) - 10 ... (bpms.max() ?? 0) + 5
    }

    /// 0초, 1분, 2분… 마다 축 라벨을 단다.
    private var minuteMarks: [Double] {
        let lastSeconds = points.last?.seconds ?? 0
        return Array(stride(from: 0, through: lastSeconds, by: 60))
    }

    var body: some View {
        Chart {
            ForEach(points) { point in
                AreaMark(
                    x: .value("경과", point.seconds),
                    yStart: .value("BPM", yDomain.lowerBound),
                    yEnd: .value("BPM", point.bpm)
                )
                .foregroundStyle(
                    LinearGradient(colors: [.green.opacity(0.3), .green.opacity(0.02)], startPoint: .top, endPoint: .bottom)
                )
                .interpolationMethod(.catmullRom)

                LineMark(x: .value("경과", point.seconds), y: .value("BPM", point.bpm))
                    .foregroundStyle(.green)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    .interpolationMethod(.catmullRom)
            }

            RuleMark(y: .value("목표", recovery.targetBPM))
                .foregroundStyle(.green)
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .annotation(position: .top, alignment: .leading) {
                    Text("목표 \(recovery.targetBPM) BPM 구간")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.green)
                }

            if let last = points.last {
                PointMark(x: .value("경과", last.seconds), y: .value("BPM", last.bpm))
                    .symbol {
                        Circle()
                            .strokeBorder(.green, lineWidth: 3)
                            .background(Circle().fill(.background))
                            .frame(width: 14, height: 14)
                    }
            }
        }
        .chartYScale(domain: yDomain)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: minuteMarks) { value in
                AxisValueLabel {
                    if let seconds = value.as(Double.self) {
                        Text(seconds == 0 ? "세트 직후 (0분)" : "\(Int(seconds / 60))분 경과")
                    }
                }
            }
        }
        .frame(height: 160)
        .accessibilityElement()
        .accessibilityLabel("심박수 회복 추이 그래프")
        .accessibilityValue(
            "최고 \(recovery.peakBPM ?? 0) BPM, 현재 \(recovery.currentBPM ?? 0) BPM, 목표 \(recovery.targetBPM) BPM"
        )
    }
}

#Preview {
    let start = Date(timeIntervalSince1970: 0)
    let samples = (0...150).map { second in
        HeartRateSample(bpm: Int((100 + 56 * exp(-Double(second) / 50)).rounded()), date: start.addingTimeInterval(Double(second)))
    }
    return RecoveryCard(recovery: HeartRateRecovery(targetBPM: 115, samples: samples), badge: "목표: 115 BPM 이하")
        .padding()
        .background(Color(.systemGroupedBackground))
}
