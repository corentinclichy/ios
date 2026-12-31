import NimbraCore
import SwiftUI

/// Whether the user is free for an event: what is in its way, that nothing is, or the other
/// time already asked for.
struct FreeLine: View {
    @Environment(AppModel.self) private var app
    let event: CalendarEvent

    var body: some View {
        if let asked = app.calendar.askedFor[event.uid] {
            line(String(localized: "Asked to move to \(CalendarWords.shortDay(asked) + ", " + CalendarWords.time(asked))"), .accentAmber)
        } else if !event.isAllDay {
            if let clash = app.calendar.book.clashes(with: event).first {
                line(Self.conflict(with: clash, in: app.calendar.book), .accentRose)
            } else {
                line(String(localized: "You’re free then"), .accentMint)
            }
        }
    }

    /// "Conflict with Lunch, 13:00"; one of a hidden calendar is only Busy.
    static func conflict(with event: CalendarEvent, in book: CalendarBook) -> String {
        let title = book.entry(event.key).map(\.shownTitle) ?? String(localized: "Busy")
        let conflict = String(localized: "Conflict with \(title)")
        return event.isAllDay ? conflict : "\(conflict), \(CalendarWords.time(event.start.date))"
    }

    private func line(_ text: String, _ color: Color) -> some View {
        Text(verbatim: text)
            .nimbraText(.subheadMedium)
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}
