import SwiftUI

/// 타이머 카드 안의 현재 심박수. Watch가 연결됐을 때만 보인다.
struct HeartRateSection: View {
    let bpm: Int?
    @ScaledMetric(relativeTo: .largeTitle) private var bpmFontSize: CGFloat = 44

    var body: some View {
        VStack(spacing: 8) {
            Text("현재 심박수")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(bpm.map(String.init) ?? "--")
                    .font(.system(size: bpmFontSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("BPM")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("restTimer.currentBPM")

            if let bpm {
                Label("\(bpm) BPM 실시간 심박수 연동 중", systemImage: "heart.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.green.opacity(0.12), in: .capsule)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    HeartRateSection(bpm: 128)
        .padding()
}
