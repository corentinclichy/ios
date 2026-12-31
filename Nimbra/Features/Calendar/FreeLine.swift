import NimbraCore
import SwiftUI

/// Whether the user is free for an event: what is in its way, that nothing is, or the other
/// time already asked for.
struct FreeLine: View {
    @Environment(AppModel.self) private var app
    let event: CalendarEvent

    static func words(asked time: Date) -> String {
        String(localized: "Asked to move to \(CalendarWords.shortDay(time) + ", " + CalendarWords.time(time))")
    }

    var body: some View {
        if let time = app.asked(of: event)?.time {
            Text(verbatim: Self.words(asked: time))
                .nimbraText(.subheadMedium)
                .foregroundStyle(Color.accentAmber)
                .fixedSize(horizontal: false, vertical: true)
        } else if !event.isAllDay, event.answer != .no {
            FreeWords(start: event.start.date, end: event.end.date, moving: event, isSettled: event.answer == .yes)
        }
    }
}
