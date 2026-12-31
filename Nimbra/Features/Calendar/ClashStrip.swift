import NimbraCore
import SwiftUI

/// A meeting and the one event in its way, each a bar on the same hours, with what they share
/// shaded: how much of the meeting is taken. The words beside it say the same.
struct ClashStrip: View {
    @Environment(AppModel.self) private var app
    let event: CalendarEvent
    let clash: CalendarEvent

    private static let hour: TimeInterval = 60 * 60
    private static let bar: CGFloat = 24
    private static let labels: CGFloat = 18

    var body: some View {
        let span = span
        GeometryReader { area in
            let width = area.size.width
            let x = { (date: Date) in
                min(max(date.timeIntervalSince(span.lowerBound) / span.upperBound.timeIntervalSince(span.lowerBound), 0), 1) * width
            }
            let bar = { (start: Date, end: Date) in max(x(end) - x(start), 4) }
            ZStack(alignment: .topLeading) {
                Text(verbatim: CalendarWords.hour(span.lowerBound))
                Text(verbatim: CalendarWords.hour(span.upperBound)).frame(width: width, alignment: .trailing)
                let shared = max(event.start.date, clash.start.date)
                Rectangle()
                    .fill(Color.accentRose.opacity(0.14))
                    .frame(width: bar(shared, min(event.end.date, clash.end.date)), height: Self.bar * 2 + 8)
                    .offset(x: x(shared), y: Self.labels)
                label(AppModel.eventTitle(event.title))
                    .frame(width: bar(event.start.date, event.end.date), height: Self.bar, alignment: .leading)
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accent, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                    .offset(x: x(event.start.date), y: Self.labels + 2)
                label(entry?.shownTitle ?? String(localized: "Busy"))
                    .frame(width: bar(clash.start.date, clash.end.date), height: Self.bar, alignment: .leading)
                    .background(color.opacity(0.2), in: .rect(cornerRadius: 7))
                    .offset(x: x(clash.start.date), y: Self.labels + Self.bar + 6)
            }
            .nimbraText(.caption)
            .foregroundStyle(Color.textTertiary)
        }
        .frame(height: Self.labels + Self.bar * 2 + 8)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityHidden(true)
    }

    private func label(_ title: String) -> some View {
        Text(verbatim: title)
            .lineLimit(1)
            .foregroundStyle(Color.textPrimary)
            .padding(.horizontal, 7)
    }

    private var entry: CalendarBook.Entry? { app.calendar.book.entry(clash.key) }

    private var color: Color { entry.flatMap { $0.isBusy ? nil : Color(calendar: $0.color) } ?? .textTertiary }

    /// Whole hours around both. One much longer than the meeting is cut around it.
    private var span: ClosedRange<Date> {
        let around = max(event.end.date.timeIntervalSince(event.start.date), Self.hour)
        let from = max(min(event.start.date, clash.start.date), event.start.date.addingTimeInterval(-around))
        let to = min(max(event.end.date, clash.end.date), event.end.date.addingTimeInterval(around))
        let days = Calendar.days
        let first = days.dateInterval(of: .hour, for: from)?.start ?? from
        let last = days.dateInterval(of: .hour, for: to).map { $0.start == to ? to : $0.end } ?? to
        return first...max(last, first.addingTimeInterval(Self.hour))
    }
}
