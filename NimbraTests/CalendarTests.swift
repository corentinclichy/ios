import Foundation
import NimbraCore
import Testing
@testable import Nimbra

/// The calendars in the app: read, changed with their undo time, answered from an email.
@MainActor
struct CalendarTests {
    private typealias Make = CalendarFixture

    private func signedIn(_ events: [CalendarEvent], undoSeconds: UInt32 = 5) async -> (AppModel, FakeEngine, TestClock) {
        let engine = FakeEngine(accounts: [Fixture.gmail])
        engine.state.withLock { state in
            state.calendar.accounts = [Make.google]
            state.calendar.kept["c1"] = Make.agenda(events)
            state.undoSendSeconds = undoSeconds
        }
        let app = Fixture.app(engine)
        let clock = TestClock(now: Make.at(8))
        app.clock = clock.clock
        await app.start()
        app.calendar.day = Make.today
        await app.loadCalendar()
        return (app, engine, clock)
    }

    private func calls(_ engine: FakeEngine) -> [String] { engine.state.withLock { $0.calendar.calls } }

    private func waitFor(_ condition: () -> Bool) async {
        for _ in 0..<2_000 where !condition() { await Task.yield(); try? await Task.sleep(for: .milliseconds(1)) }
    }

    // MARK: Changes

    @Test func anAnswerShowsAtOnceAndGoesAfterTheUndoTime() async {
        let invitation = Make.invitation("meeting", 15, 16)
        let (app, engine, clock) = await signedIn([invitation])
        #expect(app.calendarWaiting == 1)
        app.answer(invitation, .yes)
        #expect(app.calendarWaiting == 0)
        #expect(calls(engine).isEmpty)
        await waitFor { clock.sleeping > 0 }
        clock.advance(by: .seconds(5))
        await waitFor { !calls(engine).isEmpty }
        #expect(calls(engine) == ["answer meeting yes this"])
    }

    @Test func undoneTheProviderNeverHearsOfIt() async {
        let event = Make.event("lunch", 12, 13)
        let (app, engine, clock) = await signedIn([event])
        app.delete(event)
        #expect(app.calendar.book.entries(on: Make.today).isEmpty)
        if let undo = app.toast?.action { await app.run(undo) }
        #expect(app.calendar.book.entries(on: Make.today).count == 1)
        clock.advance(by: .seconds(10))
        await app.sendCalendarChanges()
        #expect(calls(engine).isEmpty)
    }

    @Test func aRefusedChangeGoesBackAndSaysWhy() async {
        let invitation = Make.invitation("meeting", 15, 16)
        let (app, engine, _) = await signedIn([invitation])
        engine.state.withLock { $0.calendar.refusal = .Offline }
        app.answer(invitation, .no)
        await app.sendCalendarChanges()
        #expect(app.calendar.book.events.first?.answer == .waiting)
        #expect(app.toast?.text == CalendarError.Offline.changeWords)
    }

    @Test func leavingTheAppSendsWhatWaits() async {
        let (app, engine, _) = await signedIn([])
        var draft = Make.event("new", 9, 10).draft
        draft.title = "Lunch"
        app.create(draft, in: Make.calendar())
        #expect(app.calendar.book.entries(on: Make.today).count == 1)
        await app.sendCalendarChanges()
        #expect(calls(engine) == ["create c1 own Lunch"])
    }

    // MARK: Reading

    @Test func offlineTheCalendarStaysAsItWas() async {
        let (app, engine, _) = await signedIn([Make.event("lunch", 12, 13)])
        engine.state.withLock { $0.calendar.refreshFailure = .Offline }
        await app.loadCalendar(again: true)
        #expect(app.calendar.book.entries(on: Make.today).count == 1)
        guard case .Offline = app.calendar.troubles["c1"] else {
            Issue.record("the page should say it is offline")
            return
        }
    }

    // MARK: Signing in

    @Test func googleSaysItIsNotSetUpWithoutItsOwnClient() async {
        let (app, engine, _) = await signedIn([])
        let error = await app.connectCalendar(.google, email: "me@example.com") { _, _ in
            Issue.record("the page should not open")
            return nil
        }
        guard case .NotSetUp = error else {
            Issue.record("the mail's client is not the calendar's")
            return
        }
        #expect(calls(engine).isEmpty)
    }

    @Test func aPageClosedConnectsNothingAndSaysNothing() async {
        let (app, engine, _) = await signedIn([])
        let error = await app.connectCalendar(.microsoft, email: nil) { _, _ in nil }
        #expect(error == nil)
        #expect(calls(engine).last == "cancel request")
        #expect(app.calendar.accounts.count == 1)
    }

    // MARK: Invitations in emails

    private func invite(_ uid: String) throws -> CalendarInvite {
        let text = """
        BEGIN:VCALENDAR
        METHOD:REQUEST
        BEGIN:VEVENT
        UID:\(uid)
        DTSTART;VALUE=DATE:20261215
        SUMMARY:Meeting
        END:VEVENT
        END:VCALENDAR
        """
        return try #require(CalendarInvite.parse(text))
    }

    @Test func anInvitationIsAnsweredInTheCalendarOfTheAddressItCameTo() async throws {
        var invitation = Make.invitation("meeting", 15, 16)
        invitation.uid = "meeting@example.com"
        let (app, _, _) = await signedIn([invitation])
        let mail = try #require(app.accounts.first)
        app.calendar.accounts = [CalendarAccount(id: "c1", service: .google, email: mail.email)]
        #expect(try app.event(for: invite("meeting@example.com"), in: mail.id)?.id == "meeting")
        #expect(try app.event(for: invite("another@example.com"), in: mail.id) == nil)
        app.calendar.accounts = [CalendarAccount(id: "c1", service: .google, email: "someone@else.example")]
        #expect(try app.event(for: invite("meeting@example.com"), in: mail.id) == nil)
    }

    @Test func theDayOpensOnItsInvitation() async {
        let invitation = Make.invitation("meeting", 15, 16, on: Make.day(17))
        let (app, _, _) = await signedIn([invitation])
        app.openCalendar(for: invitation)
        #expect(app.calendar.isOpen)
        #expect(app.calendar.day == Make.day(17))
        #expect(app.openInvitation?.id == "meeting")
        app.closeCalendar()
        #expect(app.openInvitation == nil)
    }

    @Test func anotherTimeIsAskedForInAnEmailToRead() async {
        let invitation = Make.invitation("meeting", 15, 16)
        let (app, engine, _) = await signedIn([invitation])
        await app.ask(for: TimeStretch(Make.at(17), Make.at(18)), of: invitation)
        #expect(app.composer?.to == ["ana@example.com"])
        #expect(app.composer?.text.contains("Ana") == true)
        #expect(calls(engine).isEmpty)
    }
}
