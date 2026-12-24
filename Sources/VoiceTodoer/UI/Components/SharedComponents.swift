import SwiftUI

/// S3 VoiceTodoer logo rendered natively in SwiftUI.
struct VoiceTodoerLogoView: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.188, green: 0.82, blue: 0.345))
            HStack(spacing: size * 0.08) {
                Capsule()
                    .fill(Color(red: 0.043, green: 0.043, blue: 0.07))
                    .frame(width: size * 0.105, height: size * 0.27)
                Capsule()
                    .fill(Color(red: 0.043, green: 0.043, blue: 0.07))
                    .frame(width: size * 0.105, height: size * 0.54)
                Capsule()
                    .fill(Color(red: 0.043, green: 0.043, blue: 0.07))
                    .frame(width: size * 0.105, height: size * 0.36)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Blue horizontal insertion indicator with a left dot for drag-to-reorder.
struct DropInsertionLine: View {
    var body: some View {
        HStack(spacing: 0) {
            Circle()
                .fill(Color.accentColor)
                .frame(width: 7, height: 7)
            Rectangle()
                .fill(Color.accentColor)
                .frame(height: 2)
        }
        .allowsHitTesting(false)
    }
}

/// Icon button with a reliable hover tooltip inside NSPopover.
struct ActionIconButton: View {
    let systemName: String
    let tint: Color
    let tooltip: String
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13))
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .overlay(alignment: .top) {
            if isHovering {
                Text(tooltip)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.primary)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor))
                            .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5)
                    )
                    .offset(y: -26)
                    .allowsHitTesting(false)
                    .zIndex(100)
            }
        }
    }
}

/// Shared date badge chip (Overdue = red, Today = gray, other dates = orange).
struct TaskDateChip: View {
    let dueDate: Date
    var fontSize: CGFloat = 10

    var body: some View {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())
        let isOverdue = dueDate < startOfToday
        let isToday = calendar.isDateInToday(dueDate)
        let textColor: Color = isOverdue ? .red : (isToday ? .secondary : .orange)
        let bgColor: Color = isOverdue
            ? Color.red.opacity(0.16)
            : (isToday ? Color.primary.opacity(0.08) : Color.orange.opacity(0.16))
        Text(isOverdue ? "Overdue · \(Self.format(dueDate))" : Self.format(dueDate))
            .font(.system(size: fontSize, weight: .medium))
            .foregroundStyle(textColor)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(Capsule().fill(bgColor))
    }

    static func format(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInTomorrow(date) { return "Tomorrow" }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }
}
