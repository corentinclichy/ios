import NimbraCore
import SwiftUI

/// Whether the user is free from one time to another: all that is in the way, or that nothing
/// is, which is said only once every calendar was read for that time. Reads what is missing.
struct FreeWords: View {
    @Environment(AppModel.self) private var app
    let start: Date
    let end: Date
    /// The event that is or would be there: not in its own way.
    var moving: CalendarEvent?
    /// The user said yes all the same: what else is on then is only a reminder.
    var isSettled = false
    /// Offers to read again what could not be.
    var canRetry = false
    /// The time whose calendars were asked for.
    @State private var asked: TimeStretch?
    @State private var tries = 0

    private struct Reading: Equatable {
        let time: TimeStretch
        let tries: Int
    }

    /// What is said one by one; the rest is counted.
    private static let most = 3

    private var time: TimeStretch { TimeStretch(start, end) }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) { words }
            .nimbraText(.subheadMedium)
            .fixedSize(horizontal: false, vertical: true)
            .task(id: Reading(time: time, tries: tries)) {
                await app.learnCalendar(start, end)
                if !Task.isCancelled { asked = time }
            }
    }

    @ViewBuilder
    private var words: some View {
        let all = app.calendar.book.clashes(from: start, to: end, moving: moving)
        // An hour already taken is the conflict; what lasts all day is only told beside it.
        let clashes = all.hours.isEmpty ? all : all.hours
        if clashes.count > 1 {
            several(clashes)
        } else if let clash = clashes.first {
            Text(verbatim: line(clash)).foregroundStyle(isSettled ? Color.textTertiary : .accentRose)
        } else if app.knowsCalendar(start, end) {
            Text("You’re free then").foregroundStyle(Color.accentMint)
        } else if asked == time {
            Text("Not all your calendars could be read for that day.").foregroundStyle(Color.accentAmber)
            if canRetry {
                CardLink("Try again") {
                    asked = nil
                    tries += 1
                }
            }
        } else {
            Text("Checking…").foregroundStyle(Color.textTertiary)
        }
        if !all.hours.isEmpty {
            ForEach(all.filter(\.isAllDay).prefix(1), id: \.key) { day in
                Text(verbatim: CalendarWords.allDay(title(day)))
                    .nimbraText(.footnote)
                    .foregroundStyle(Color.textTertiary)
            }
        }
    }

    private func several(_ clashes: [CalendarEvent]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(clashes.count) conflicts").foregroundStyle(isSettled ? Color.textTertiary : .accentRose)
            ForEach(clashes.prefix(Self.most), id: \.key) { clash in
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: title(clash)).foregroundStyle(Color.textPrimary)
                    if !clash.isAllDay {
                        Text(verbatim: CalendarWords.hours(clash)).foregroundStyle(Color.textTertiary)
                    }
                }
                .nimbraText(.footnote)
                .accessibilityElement(children: .combine)
            }
            if clashes.count > Self.most {
                Text("+\(clashes.count - Self.most) more")
                    .nimbraText(.footnote)
                    .foregroundStyle(Color.textTertiary)
            }
        }
    }

    /// "Conflict with Lunch, 13:00 – 14:00".
    private func line(_ clash: CalendarEvent) -> String {
        let title = title(clash)
        let words = isSettled ? String(localized: "At the same time as \(title)") : String(localized: "Conflict with \(title)")
        return clash.isAllDay ? words : "\(words), \(CalendarWords.hours(clash))"
    }

    /// One of a hidden calendar is only Busy.
    private func title(_ clash: CalendarEvent) -> String {
        app.calendar.book.entry(clash.key).map(\.shownTitle) ?? String(localized: "Busy")
    }
}

extension [CalendarEvent] {
    /// Those at an hour, without the ones of whole days.
    var hours: [CalendarEvent] { filter { !$0.isAllDay } }
}
