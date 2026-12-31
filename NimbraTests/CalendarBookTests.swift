import Foundation
import NimbraCore
import Testing
@testable import Nimbra

/// What the calendar's page shows of a day, and where.
struct CalendarBookTests {
    private typealias Make = CalendarFixture

    @Test func aHiddenCalendarSaysOnlyThatTheTimeIsTaken() {
        let calendars = [Make.calendar(shown: false), Make.calendar("holidays", shown: false, own: false)]
        var free = Make.event("free", 14, 15)
        free.free = true
        let book = Make.book([Make.event("a", 9, 10), Make.event("b", 11, 12, in: ("c1", "holidays")), free], calendars: calendars)
        #expect(book.entries(on: Make.today).map(\.event.id) == ["a"])
        #expect(book.entries(on: Make.today).allSatisfy { $0.isBusy })
    }

    @Test func anEventInTwoCalendarsIsThereOnceWhereItIsAnswered() {
        var copy = Make.event("copy", 9, 10, in: ("c1", "team"))
        copy.uid = "same"
        var invited = Make.invitation("invited", 9, 10)
        invited.uid = "same"
        let book = Make.book([copy, invited], calendars: [Make.calendar(), Make.calendar("team")])
        #expect(book.entries(on: Make.today).map(\.event.id) == ["invited"])
    }

    @Test func anEventOverMidnightIsOnBothDays() {
        let book = Make.book([Make.event("night", 22, 26)])
        let next = Make.day(16)
        #expect(book.entries(on: Make.today).count == 1)
        #expect(book.entries(on: next).count == 1)
        #expect(book.entries(on: Make.day(17)).isEmpty)
        let layout = DayLayout(book.entries(on: next), on: next)
        #expect(layout.blocks.first?.start == 0)
        #expect(layout.blocks.first?.end == 2)
        #expect(layout.hours == 0..<21)
    }

    @Test func eventsAtTheSameTimeShareTheWidth() {
        let book = Make.book([Make.event("a", 9, 11), Make.event("b", 10, 12), Make.event("c", 11, 12), Make.event("d", 12, 13)])
        let blocks = DayLayout(book.entries(on: Make.today), on: Make.today).blocks
        #expect(blocks.map(\.entry.event.id) == ["a", "b", "c", "d"])
        #expect(blocks.map(\.column) == [0, 1, 0, 0])
        #expect(blocks.map(\.columns) == [2, 2, 2, 1])
    }

    @Test func aClashLeavesOutWhatWasRefusedAndTheEventItself() {
        var refused = Make.invitation("refused", 15, 16)
        refused.answer = .no
        let meeting = Make.invitation("meeting", 15, 16)
        let book = Make.book([refused, meeting, Make.event("call", 15.5, 16), Make.event("after", 16, 17)])
        #expect(book.clashes(with: meeting).map(\.id) == ["call"])
    }

    @Test func otherTimesAreFree() {
        let meeting = Make.invitation("meeting", 15, 16)
        let book = Make.book([meeting, Make.event("call", 15.5, 16)])
        let times = book.otherTimes(for: meeting, after: Make.at(9), count: 8)
        #expect(!times.isEmpty)
        #expect(times.allSatisfy { $0.start >= Make.at(9) && book.clashes(from: $0.start, to: $0.end, moving: meeting).isEmpty })
    }

    @Test func anInvitationThatRepeatsWaitsOnce() {
        var first = Make.invitation("first", 9, 10)
        first.series = "weekly"
        var second = Make.invitation("second", 9, 10, on: Make.day(22))
        second.series = "weekly"
        let book = Make.book([second, first, Make.invitation("past", 6, 7)])
        #expect(book.waiting(after: Make.at(8)).map(\.id) == ["first"])
    }

    // MARK: Changes on their way

    @Test func movingASeriesKeepsItsOtherDays() {
        var first = Make.event("first", 9, 10)
        first.series = "weekly"
        var second = Make.event("second", 9, 10, on: Make.day(22))
        second.series = "weekly"
        var draft = first.draft
        draft.start = EventTime(at: Make.at(11))
        draft.end = EventTime(at: Make.at(12.5))
        let all = CalendarChange(kind: .update(first, draft, .all)).applied(to: [first, second])
        #expect(all.map(\.start.date) == [Make.at(11), Make.at(11, on: Make.day(22))])
        #expect(all.map(\.end.date) == [Make.at(12.5), Make.at(12.5, on: Make.day(22))])
        let one = CalendarChange(kind: .update(first, draft, .this)).applied(to: [first, second])
        #expect(one[1] == second)
    }

    @Test func deletingFromATimeOnLeavesThoseBefore() {
        let events = [15, 22, 29].map { day in
            var event = Make.event("\(day)", 9, 10, on: Make.day(day))
            event.series = "weekly"
            return event
        }
        #expect(CalendarChange(kind: .delete(events[1], .following)).applied(to: events).map(\.id) == ["15"])
        #expect(CalendarChange(kind: .delete(events[1], .this)).applied(to: events).map(\.id) == ["15", "29"])
    }
}
