/// 휴식 중 심박수가 목표 BPM까지 회복되는 상태.
/// BPM 휴식의 완료 판정과 회복 추이 표시에 쓴다.
public struct HeartRateRecovery: Equatable, Sendable {
    public var targetBPM: Int
    public private(set) var samples: [HeartRateSample]

    public init(targetBPM: Int, samples: [HeartRateSample] = []) {
        self.targetBPM = targetBPM
        self.samples = samples
    }

    public mutating func record(_ sample: HeartRateSample) {
        samples.append(sample)
    }

    /// 휴식 중 가장 높았던 심박수.
    public var peakBPM: Int? {
        samples.map(\.bpm).max()
    }

    /// 가장 최근 심박수.
    public var currentBPM: Int? {
        samples.last?.bpm
    }

    /// 목표 BPM에서 현재 심박수를 뺀 값. 현재가 목표보다 높으면 음수다.
    public var bpmToTarget: Int? {
        currentBPM.map { targetBPM - $0 }
    }

    /// 현재 심박수가 목표 BPM 이하인지. 아직 잰 값이 없으면 false.
    public var isRecovered: Bool {
        guard let currentBPM else { return false }
        return currentBPM <= targetBPM
    }
}
