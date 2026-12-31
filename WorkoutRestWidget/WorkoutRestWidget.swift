import SwiftUI

struct RestCountdown: View {
    let interval: ClosedRange<Date>

    var body: some View {
        Text(timerInterval: interval, countsDown: true, showsHours: false)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}
