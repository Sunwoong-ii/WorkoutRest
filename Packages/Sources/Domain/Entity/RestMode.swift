/// 휴식을 끝내는 방식.
public enum RestMode: Equatable, Sendable {
    /// 정해 둔 시간만큼 쉰다.
    case fixed(Duration)
    /// 심박수가 목표 BPM 이하로 내려오면 끝난다.
    case heartRate(targetBPM: Int)
}

extension RestMode {
    /// 고정 시간 휴식에서 고를 수 있는 시간. 0:30부터 3:30까지 30초 간격.
    public static let fixedPresets: [Duration] = stride(from: 30, through: 210, by: 30).map { .seconds($0) }
}
