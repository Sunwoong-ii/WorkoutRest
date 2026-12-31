import Foundation
import Testing
@testable import WorkoutRest

struct WorkoutActivityTests {
    typealias State = WorkoutActivityAttributes.ContentState

    @Test
    func 만료된_휴식만_다음_세트로_표시한다() {
        let rest = State(restStart: Date(timeIntervalSince1970: 100), seconds: 90, setNumber: 2)
        #expect(rest.visibleSet(isStale: false) == 2)
        #expect(rest.visibleSet(isStale: true) == 3)
        #expect(State(restStart: nil, seconds: 90, setNumber: 3).visibleSet(isStale: true) == 3)
    }

    @Test
    func 잠금화면은_저장된_시작시각을_기준으로_남은_시간을_계산한다() throws {
        let start = Date(timeIntervalSince1970: 100)
        let state = State(restStart: start, seconds: 90)
        #expect(state.rest?.upperBound == start.addingTimeInterval(90))
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(State.self, from: data) == state)
    }

    @Test
    func 휴식이_없으면_카운트다운을_표시하지_않는다() {
        #expect(State(restStart: nil, seconds: 90).rest == nil)
        #expect(State(restStart: Date(timeIntervalSince1970: 100), seconds: 0).rest == nil)
    }
}
