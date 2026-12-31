import NimbraCore
import SwiftUI

/// A meeting's invitation in the email it came with: whether the user is free then, their
/// answer, the day it falls on, and another time to ask for when something is in the way.
/// What it says of the time is the calendar's copy, which has every later change.
struct InvitationCard: View {
    @Environment(AppModel.self) private var app
    let message: Message
    let thread: MailThread.ID
    @State private var invite: CalendarInvite?
    @State private var isLookedUp = false
    @State private var proposing: Proposal?
    @State private var asking: (time: TimeStretch, event: CalendarEvent, from: Account.ID?)?
    /// No other time is free: there is no list of them to open.
    @State private var isFull = false
    /// Search is a sheet over the calendar's page: the day opens over it.
    @State private var showsDay = false

    private struct Proposal: Identifiable {
        let event: CalendarEvent
        var id: EventKey { event.key }
    }

    private var file: Attachment? {
        message.attachments.first { CalendarInvite.isInvite(name: $0.name, mime: $0.mime) }
    }

    var body: some View {
        Group {
            if let invite {
                card(invite)
            } else if file != nil {
                // Something for the task below to run on.
                Color.clear.frame(height: 0)
            }
        }
        .task(id: file) {
            guard let file, invite == nil, let read = await app.invitation(in: file, of: thread), read.asks else { return }
            invite = read
            await app.lookUp(read, in: message, of: thread.account)
            isLookedUp = true
        }
        .sheet(item: $proposing, onDismiss: ask) { proposal in
            OtherTimesSheet(event: proposal.event) { asking = ($0, proposal.event, $1) }
        }
        .fullScreenCover(isPresented: $showsDay) {
            CalendarPage {
                app.closeCalendar()
                showsDay = false
            }
        }
    }

    private func card(_ invite: CalendarInvite) -> some View {
        // Once it is found, all that is said is the calendar's: the email could say anything.
        let event = app.event(for: invite, in: message, of: thread.account)
        let title = AppModel.eventTitle(event?.title ?? invite.title)
        let when = event.map(CalendarWords.when) ?? invite.when
        let was = event.flatMap { app.movedFrom($0, invite: invite) }
        return VStack(alignment: .leading, spacing: 0) {
            // Moved, what is new is when it is.
            Text(verbatim: was == nil ? title : when)
                .nimbraText(.headline)
                .foregroundStyle(Color.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let was {
                Text("instead of \(CalendarWords.day(was) + ", " + CalendarWords.time(was))")
                    .nimbraText(.subhead)
                    .foregroundStyle(Color.textTertiary)
                    .padding(.top, 2)
            }
            Text(verbatim: was == nil ? when : title)
                .nimbraText(.subhead)
                .foregroundStyle(Color.textPrimary)
                .padding(.top, was == nil ? 4 : 8)
            if let place = event?.place ?? invite.location, !place.isEmpty {
                Text(verbatim: place)
                    .nimbraText(.subhead)
                    .foregroundStyle(Color.textTertiary)
                    .lineLimit(2)
                    .padding(.top, 2)
            }
            if let event {
                answers(event, isOneTime: invite.recurrence != nil)
            } else if app.calendar.isRead, !isConnected(invite) {
                Text("Connect your calendar to see if you’re free, and to answer.")
                    .nimbraText(.subhead)
                    .foregroundStyle(Color.textTertiary)
                    .padding(.top, 6)
                CardLink("Connect") { app.openCalendar() }
            } else if !isLookedUp {
                Text("Loading…")
                    .nimbraText(.subhead)
                    .foregroundStyle(Color.textTertiary)
                    .padding(.top, 6)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.borderStrong))
    }

    /// The calendar of the address it came to is connected.
    private func isConnected(_ invite: CalendarInvite) -> Bool {
        // Which address that is cannot be told: connecting one would not help.
        app.invited(by: invite, in: message, of: thread.account) == nil || !app.calendars(for: invite, in: message, of: thread.account).isEmpty
    }

    /// `isOneTime`: the email is about one time of a meeting that repeats.
    @ViewBuilder
    private func answers(_ event: CalendarEvent, isOneTime: Bool) -> some View {
        let isOver = event.end.date <= app.clock.now()
        let clashes = isOver || event.answer == .no ? [] : app.calendar.book.clashes(with: event)
        let isAsked = app.asked(of: event) != nil || app.isAsking(of: event)
        let isOpen = !clashes.isEmpty && event.answer != .yes && !isAsked
        if !app.hasNetwork, app.canAnswer(event) {
            Text("Offline: you can’t answer for now. An email goes once you’re back.")
                .nimbraText(.footnote)
                .foregroundStyle(Color.accentAmber)
                .padding(.top, 6)
        }
        if !isOver, !event.isAllDay, event.answer != .no {
            FreeWords(start: event.start.date, end: event.end.date, moving: event, isSettled: event.answer == .yes, canRetry: true)
                .padding(.top, 6)
        }
        if event.series != nil { series(event, isOneTime: isOneTime) }
        if isOpen, clashes.hours.count == 1, let clash = clashes.hours.first {
            ClashStrip(event: event, clash: clash).padding(.top, 10)
        }
        if !isOver { asked(event) }
        if app.canAnswer(event) {
            EventAnswers(event: event, times: event.series == nil || isOneTime ? .this : nil)
                .padding(.top, 14)
            given(event)
        }
        if isOpen, event.host != nil, app.sender(for: event) != nil {
            NearTimes(event: event, isFull: $isFull) { time in Task { await app.ask(for: time, of: event) } }
                .padding(.top, 14)
        }
        HStack(spacing: 12) {
            CardLink("Show the day") {
                app.openCalendar(for: event)
                // Under Search's sheet, it would not be seen.
                if app.isSearching {
                    app.calendar.isOpen = false
                    showsDay = true
                }
            }
            Spacer(minLength: 0)
            if isOpen, event.host != nil, !isFull {
                CardLink("Other times") { proposing = Proposal(event: event) }
            }
        }
        .padding(.top, 4)
        .padding(.bottom, -10)
    }

    /// Of a meeting that repeats: how many of its next times do not fit, once all are known.
    @ViewBuilder
    private func series(_ event: CalendarEvent, isOneTime: Bool) -> some View {
        let next = app.calendar.book.clashes(ofSeries: event, after: app.clock.now())
        Group {
            if isOneTime {
                Text("This meeting repeats. Your answer is for this time only.")
            } else if event.isWaiting, next.clashing > 0, let first = next.times.first, let last = next.times.last, app.knowsCalendar(first.start.date, last.end.date) {
                Text("Conflicts in the next \(next.times.count) times: \(next.clashing)")
            }
        }
        .nimbraText(.footnote)
        .foregroundStyle(Color.textTertiary)
        .padding(.top, 6)
    }

    /// The other time asked for, and what its organizer still waits for.
    @ViewBuilder
    private func asked(_ event: CalendarEvent) -> some View {
        if let asked = app.asked(of: event) {
            let name = event.host?.shortName ?? ""
            VStack(alignment: .leading, spacing: 2) {
                if let time = asked.time {
                    Text(verbatim: FreeLine.words(asked: time))
                        .nimbraText(.subheadMedium)
                        .foregroundStyle(Color.accentAmber)
                }
                Group {
                    Text("Waiting for an answer from \(name).")
                    if event.isWaiting { Text("You have not answered for the time above yet.") }
                }
                .nimbraText(.footnote)
                .foregroundStyle(Color.textTertiary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
        }
    }

    /// Whether who invited knows the answer yet.
    @ViewBuilder
    private func given(_ event: CalendarEvent) -> some View {
        if let name = event.host?.shortName, !event.isWaiting {
            Group {
                if app.isAnswering(event) {
                    Text("\(name) will know in a few seconds.")
                } else {
                    switch event.answer {
                    case .yes: Text("\(name) has your yes.")
                    case .maybe: Text("\(name) has your maybe.")
                    case .no: Text("\(name) has your no.")
                    case .waiting, nil: EmptyView()
                    }
                }
            }
            .nimbraText(.footnote)
            .foregroundStyle(Color.textTertiary)
            .padding(.top, 8)
        }
    }

    private func ask() {
        guard let asking else { return }
        self.asking = nil
        Task { await app.ask(for: asking.time, of: asking.event, from: asking.from) }
    }
}
