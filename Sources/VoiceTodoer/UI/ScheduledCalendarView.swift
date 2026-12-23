import SwiftUI

/// Compact monthly calendar for the Scheduled tab with task dot indicators.
struct ScheduledCalendarView: View {
    let scheduledTasks: [TodoTask]
    @Binding var selectedDate: Date

    @State private var displayedMonth: Date = Date()

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    var body: some View {
        VStack(spacing: 8) {
            // Month navigation header
            HStack {
                Button {
                    shiftMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderless)

                Spacer()

                Text(monthTitle)
                    .font(.system(size: 12, weight: .semibold))

                Spacer()

                if !calendar.isDate(displayedMonth, equalTo: Date(), toGranularity: .month) {
                    Button("Today") {
                        let now = Date()
                        displayedMonth = now
                        selectedDate = calendar.startOfDay(for: now)
                    }
                    .buttonStyle(.borderless)
                    .font(.caption2)
                }

                Button {
                    shiftMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderless)
            }

            // Weekday headers
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(calendar.veryShortWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // Days grid
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(daysInMonthGrid().enumerated()), id: \.offset) { _, day in
                    if let day {
                        let isSelected = calendar.isDate(day, inSameDayAs: selectedDate)
                        let isToday = calendar.isDateInToday(day)
                        let hasTasks = hasTasks(on: day)

                        Button {
                            selectedDate = calendar.startOfDay(for: day)
                        } label: {
                            VStack(spacing: 2) {
                                Text("\(calendar.component(.day, from: day))")
                                    .font(.system(size: 11, weight: (isSelected || isToday) ? .semibold : .regular))
                                    .foregroundStyle(
                                        isSelected ? .white : (isToday ? Color.accentColor : .primary)
                                    )
                                    .frame(width: 24, height: 22)
                                    .background(
                                        Circle()
                                            .fill(isSelected ? Color.accentColor : Color.clear)
                                    )

                                Circle()
                                    .fill(hasTasks ? (isSelected ? Color.accentColor : Color.accentColor.opacity(0.85)) : Color.clear)
                                    .frame(width: 4, height: 4)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear
                            .frame(height: 28)
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private var monthTitle: String {
        displayedMonth.formatted(.dateTime.month(.wide).year())
    }

    private func shiftMonth(by value: Int) {
        if let updated = calendar.date(byAdding: .month, value: value, to: displayedMonth) {
            displayedMonth = updated
        }
    }

    private func hasTasks(on date: Date) -> Bool {
        scheduledTasks.contains { task in
            guard let dueDate = task.dueDate else { return false }
            return calendar.isDate(dueDate, inSameDayAs: date)
        }
    }

    private func daysInMonthGrid() -> [Date?] {
        guard
            let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth),
            let range = calendar.range(of: .day, in: .month, for: displayedMonth)
        else {
            return []
        }

        let firstDay = monthInterval.start
        let firstWeekday = calendar.component(.weekday, from: firstDay)
        let leadingEmptyCount = (firstWeekday - calendar.firstWeekday + 7) % 7

        var days: [Date?] = Array(repeating: nil, count: leadingEmptyCount)
        for dayOffset in 0..<range.count {
            if let date = calendar.date(byAdding: .day, value: dayOffset, to: firstDay) {
                days.append(date)
            }
        }
        return days
    }
}
