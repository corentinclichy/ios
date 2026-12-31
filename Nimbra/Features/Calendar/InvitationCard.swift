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
    @State private var asking: (time: TimeStretch, event: CalendarEvent)?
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
            await app.lookUp(read, in: thread.account, cameAt: message.date)
            isLookedUp = true
        }
        .sheet(item: $proposing, onDismiss: ask) { proposal in
            OtherTimesSheet(event: proposal.event) { asking = ($0, proposal.event) }
        }
        .fullScreenCover(isPresented: $showsDay) {
            CalendarPage {
                app.closeCalendar()
                showsDay = false
            }
        }
    }

    private func card(_ invite: CalendarInvite) -> some View {
        let event = app.event(for: invite, in: thread.account)
        // One to every time of a repeating meeting keeps the email's own.
        let known = event.flatMap { $0.series == nil || invite.recurrence != nil ? $0 : nil }
        return VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: AppModel.eventTitle(known?.title ?? invite.title))
                .nimbraText(.headline)
                .foregroundStyle(Color.textPrimary)
            Text(verbatim: known.map(CalendarWords.when) ?? invite.when)
                .nimbraText(.subhead)
                .foregroundStyle(Color.textPrimary)
                .padding(.top, 4)
            if let place = known?.place ?? invite.location, !place.isEmpty {
                Text(verbatim: place)
                    .nimbraText(.subhead)
                    .foregroundStyle(Color.textTertiary)
                    .lineLimit(2)
                    .padding(.top, 2)
            }
            if let event {
                answers(event, times: invite.recurrence == nil ? .all : .this)
            } else if app.calendar.isRead, !isConnected {
                Text("Connect your calendar to see if you’re free, and to answer.")
                    .nimbraText(.subhead)
                    .foregroundStyle(Color.textTertiary)
                    .padding(.top, 6)
                link("Connect") { app.openCalendar() }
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
    private var isConnected: Bool {
        guard let mail = app.account(thread.account) else { return false }
        return app.calendar.accounts.contains { mail.isAddress($0.email) }
    }

    @ViewBuilder
    private func answers(_ event: CalendarEvent, times: EventTimes) -> some View {
        let isOver = event.end.date <= app.clock.now()
        if !isOver { FreeLine(event: event).padding(.top, 4) }
        if app.calendar.calendar(of: event)?.answers == true {
            EventAnswers(event: event, times: event.series == nil ? .this : times)
                .padding(.top, 14)
        }
        HStack(spacing: 12) {
            link("Show the day") {
                app.openCalendar(for: event)
                // Under Search's sheet, it would not be seen.
                if app.isSearching {
                    app.calendar.isOpen = false
                    showsDay = true
                }
            }
            Spacer(minLength: 0)
            if !isOver, event.host != nil, app.calendar.askedFor[event.uid] == nil, !app.calendar.book.clashes(with: event).isEmpty {
                link("Ask \(event.host?.shortName ?? "") for another time") { proposing = Proposal(event: event) }
            }
        }
        .padding(.top, 4)
        .padding(.bottom, -10)
    }

    private func link(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .nimbraText(.subheadMedium)
                .foregroundStyle(Color.accent)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func ask() {
        guard let asking else { return }
        self.asking = nil
        Task { await app.ask(for: asking.time, of: asking.event) }
    }
}
