import NimbraCore
import SwiftUI

/// The three free times nearest an invitation that something is in the way of, in its card:
/// one tap writes the email that asks for it.
struct NearTimes: View {
    @Environment(AppModel.self) private var app
    let event: CalendarEvent
    /// No time is free in the days looked at, nor would a longer list have one.
    @Binding var isFull: Bool
    /// The time to ask for; nil: ask when would suit them.
    let ask: (TimeStretch?) -> Void
    @State private var times: [TimeStretch]?
    /// Some calendar could not be read for all of the days looked at.
    @State private var isCut = false
    @State private var tries = 0

    private nonisolated static let most = 3

    /// What the times come from: they are looked for again when any of it changes.
    private struct Source: Equatable {
        let event: EventKey
        let events: [CalendarEvent]
        let tries: Int
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let times {
                if !times.isEmpty {
                    words("Or ask \(event.host?.shortName ?? "") for a time when you’re free").padding(.bottom, 4)
                    ForEach(times, id: \.startMs) { time in
                        if time != times.first { Rectangle().fill(Color.borderSubtle).frame(height: 1) }
                        row(time)
                    }
                } else if isCut {
                    words("Not all your calendars could be read for that day.")
                    CardLink("Try again") { tries += 1 }
                } else {
                    words("No time is free around then.")
                    CardLink("Ask \(event.host?.shortName ?? "") when would suit") { ask(nil) }
                }
            } else {
                words("Checking…")
            }
        }
        .task(id: Source(event: event.key, events: app.calendar.book.events, tries: tries)) { await look() }
    }

    private func words(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .nimbraText(.footnote)
            .foregroundStyle(Color.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ time: TimeStretch) -> some View {
        Button { ask(time) } label: {
            HStack(spacing: 8) {
                Text(verbatim: "\(CalendarWords.dayTitle(time.start)), \(CalendarWords.time(time.start))")
                    .nimbraText(.subheadMedium)
                    .foregroundStyle(Color.textPrimary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Icon(.next, size: 16).foregroundStyle(Color.textTertiary)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func look() async {
        let now = app.clock.now()
        let looked = CalendarBook.daysLooked(at: event, after: now)
        await app.learnCalendar(looked.lowerBound, looked.upperBound)
        let (book, event) = (app.calendar.book, event)
        let found = await Task.detached { book.otherTimes(for: event, after: now, count: Self.most) }.value
        guard !Task.isCancelled else { return }
        isCut = !app.knowsCalendar(looked.lowerBound, looked.upperBound)
        times = found.filter { app.knowsCalendar($0.start, $0.end) }
        isFull = times?.isEmpty == true && !isCut
    }
}
