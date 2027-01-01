import Foundation
import Testing
@testable import WorkoutRest

struct WorkoutActivityTests {
    typealias State = WorkoutActivityAttributes.ContentState

    @Test
    func 이전_잠금화면의_본세트는_미구분으로_전환한다() throws {
        let data = Data(#"{"setNumber":1,"working":true}"#.utf8)
        let state = try JSONDecoder().decode(State.self, from: data)
        #expect(state.setTypeTitle == "본세트")
        #expect(state.nextSetTypeID == "unclassified")
    }

    @Test
    func 새_휴식이나_종료된_휴식에는_이전_버튼이_적용되지_않는다() {
        let start = Date(timeIntervalSince1970: 100.125)
        let state = State(restStart: start, seconds: 90)
        let id = NextSetIntent.identifier(for: start)
        #expect(state.canSkip(id: id, now: start.addingTimeInterval(25)))
        #expect(!state.canSkip(id: id, now: start.addingTimeInterval(90)))
        #expect(!State(restStart: nil, seconds: 90).canSkip(id: id, now: start))
        let next = State(restStart: start.addingTimeInterval(30), seconds: 90)
        #expect(!next.canSkip(id: id, now: start.addingTimeInterval(31)))
    }

    @Test
    func 이전_만료_신호가_와도_새_휴식의_다음세트_버튼은_유지된다() {
        let start = Date(timeIntervalSince1970: 10)
        let reset = State(restStart: start, seconds: 90)
        #expect(reset.activeRest(at: Date(timeIntervalSince1970: 30)) == reset.rest)
        #expect(reset.visibleSet(at: Date(timeIntervalSince1970: 30)) == 1)
        #expect(reset.activeRest(at: Date(timeIntervalSince1970: 100)) == nil)
    }

    @Test
    func 만료된_휴식만_다음_세트로_표시한다() {
        let rest = State(restStart: Date(timeIntervalSince1970: 100), seconds: 90, setNumber: 2)
        #expect(rest.visibleSet(at: Date(timeIntervalSince1970: 189)) == 2)
        #expect(rest.visibleSet(at: Date(timeIntervalSince1970: 190)) == 3)
        #expect(State(restStart: nil, seconds: 90, setNumber: 3).visibleSet(at: Date(timeIntervalSince1970: 190)) == 3)
    }

    @Test
    func 잠금화면은_저장된_시작시각을_기준으로_남은_시간을_계산한다() throws {
        let start = Date(timeIntervalSince1970: 100)
        let presets = [15, 30, 60, 90, 120, 180, 210]
        let state = State(
            restStart: start, seconds: 90, presetSeconds: presets,
            setTypeTitle: "미구분", nextSetTypeID: "warmup"
        )
        #expect(state.setTypeTitle == "미구분")
        #expect(state.nextSetTypeID == "warmup")
        #expect(state.presetSeconds == presets)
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
