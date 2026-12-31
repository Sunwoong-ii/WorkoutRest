import Domain
import SwiftUI

struct WorkoutCalendar: View {
    let history: [WorkoutRecord]
    @Binding var selection: Date?
    @State private var month = Date.now
    private let calendar = WorkoutDate.calendar

    private var days: [Date] {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start,
              let range = calendar.range(of: .day, in: .month, for: start) else { return [] }
        return range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: start) }
    }

    var body: some View {
        let dates = days
        let marked = Set(history.map { calendar.startOfDay(for: $0.displayDate) })
        VStack(spacing: 8) {
            HStack {
                arrow(-1)
                Spacer()
                Text("\(calendar.component(.year, from: month).formatted(.number.grouping(.never)))년 \(calendar.component(.month, from: month))월")
                    .font(.headline)
                Spacer()
                arrow(1)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                ForEach(calendar.veryShortWeekdaySymbols, id: \.self) { name in
                    Text(name).font(.caption).foregroundStyle(.secondary)
                }
                if let first = dates.first {
                    ForEach(1..<calendar.component(.weekday, from: first), id: \.self) { _ in
                        Color.clear.frame(height: 1)
                    }
                }
                ForEach(dates, id: \.self) { date in
                    dayButton(date, marked: marked.contains(date))
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func arrow(_ offset: Int) -> some View {
        Button {
            if let next = calendar.date(byAdding: .month, value: offset, to: month) {
                month = next
                selection = nil
            }
        } label: {
            Image(systemName: offset < 0 ? "chevron.left" : "chevron.right")
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(offset < 0 ? "이전 달" : "다음 달")
        .accessibilityIdentifier(offset < 0 ? "calendar.previous" : "calendar.next")
    }

    private func dayButton(_ date: Date, marked: Bool) -> some View {
        let selected = selection == date
        let number = calendar.component(.day, from: date)
        return Button {
            selection = selected ? nil : date
        } label: {
            VStack(spacing: 1) {
                Text("\(number)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(selected ? Color.white : .primary)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(selected ? Color.workoutBlue : .clear, in: .circle)
                Circle().fill(Color.workoutBlue).frame(width: 5, height: 5).opacity(marked ? 1 : 0)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(number)일" + (marked ? ", 운동 기록 있음" : ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("calendar.day.\(number)")
    }
}

#Preview {
    WorkoutCalendar(history: [], selection: .constant(nil))
}
