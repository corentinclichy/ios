import Foundation
import NimbraCore

/// A change to the calendars that was just made here: shown at once, and handed to the
/// provider when its undo time is over, as a message is (`AppModel+CalendarChanges`). Its
/// guests hear of it only then.
nonisolated struct CalendarChange: Identifiable, Sendable {
    enum Kind: Sendable {
        case create(EventDraft, in: CalendarInfo)
        case update(CalendarEvent, EventDraft, EventTimes)
        case delete(CalendarEvent, EventTimes)
        case answer(CalendarEvent, EventAnswer, EventTimes)
    }

    let id = UUID()
    let kind: Kind
    /// The provider was asked: too late to undo.
    var isSending = false

    var account: String {
        switch kind {
        case .create(_, let calendar): calendar.accountId
        case .update(let event, _, _), .delete(let event, _), .answer(let event, _, _): event.accountId
        }
    }

    /// The event changed; none yet for a new one.
    var event: CalendarEvent? {
        switch kind {
        case .create: nil
        case .update(let event, _, _), .delete(let event, _), .answer(let event, _, _): event
        }
    }

    var draft: EventDraft? {
        switch kind {
        case .create(let draft, _), .update(_, let draft, _): draft
        case .delete, .answer: nil
        }
    }

    /// The events as they are with it.
    func applied(to events: [CalendarEvent]) -> [CalendarEvent] {
        switch kind {
        case .create(let draft, let calendar):
            return events + [Self.made(draft, in: calendar)]
        case .delete(let event, let times):
            return events.filter { !Self.means($0, event, times) }
        case .answer(let event, let answer, let times):
            return events.map { Self.means($0, event, times) ? $0.with(answer: answer) : $0 }
        case .update(let event, let draft, let times):
            let moved = draft.start.date.timeIntervalSince(event.start.date)
            let length = draft.end.date.timeIntervalSince(draft.start.date)
            return events.map { other in
                guard Self.means(other, event, times) else { return other }
                var changed = other.with(draft)
                // The others of the series keep their own days.
                if other.key != event.key, !other.isAllDay, !draft.start.isDay {
                    changed.start = EventTime(at: other.start.date.addingTimeInterval(moved))
                    changed.end = EventTime(at: other.start.date.addingTimeInterval(moved + length))
                } else if other.key != event.key {
                    changed.start = other.start
                    changed.end = other.end
                }
                return changed
            }
        }
    }

    /// Whether a change to these `times` of `event` is one to `other` too.
    private static func means(_ other: CalendarEvent, _ event: CalendarEvent, _ times: EventTimes) -> Bool {
        if other.key == event.key { return true }
        guard times != .this, let series = event.series, other.series == series, other.accountId == event.accountId,
              other.calendarId == event.calendarId else { return false }
        return times == .all || other.start.date >= event.start.date
    }

    /// A new event before its provider has it: it can be looked at, not changed yet.
    private static func made(_ draft: EventDraft, in calendar: CalendarInfo) -> CalendarEvent {
        CalendarEvent(
            id: draft.key, accountId: calendar.accountId, calendarId: calendar.id, uid: draft.key, series: nil, original: nil,
            changedAlone: false, title: draft.title, start: draft.start, end: draft.end, place: draft.place, notes: draft.notes,
            join: nil, page: nil, organizer: nil, madeBy: nil, guests: draft.guests, mine: true, canChange: false, answer: nil,
            free: draft.free, private: false, markedPrivate: draft.markedPrivate, canSetFree: false, canSetPrivate: false,
            reminder: draft.reminder, color: nil
        )
    }
}
