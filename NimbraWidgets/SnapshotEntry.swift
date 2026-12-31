import WidgetKit

/// A widget at one time.
nonisolated struct SnapshotEntry: TimelineEntry {
    let date: Date
    /// Nothing until the app has listed some mail.
    let snapshot: WidgetSnapshot?
    /// The conversation just done, while Undo is offered.
    var undo: WidgetSnapshot.Held?
    var isTogether = false

    /// What the app wrote last, from now on, worked out at once: iOS goes from one entry to the
    /// next by itself, and only counts drawing it all again.
    static func timeline(followsSun: Bool, now: Date = .now, calendar: Calendar = .current) -> [SnapshotEntry] {
        guard let kept = WidgetSnapshot.load(from: KeychainItems(service: WidgetSnapshot.service)) else {
            return [SnapshotEntry(date: now, snapshot: nil)]
        }
        let shown = kept.shown
        if followsSun {
            // The sun moves on, until midnight.
            let midnight = calendar.startOfDay(for: now.addingTimeInterval(24 * 3600))
            return stride(from: now, to: max(midnight, now.addingTimeInterval(1)), by: 20 * 60).map {
                SnapshotEntry(date: $0, snapshot: shown)
            }
        }
        let ends = kept.held.map { $0.since.addingTimeInterval(WidgetSnapshot.Held.undoLasts) }
        guard let ends, ends > now else { return [SnapshotEntry(date: now, snapshot: shown)] }
        return [
            SnapshotEntry(date: now, snapshot: shown, undo: kept.held),
            SnapshotEntry(date: ends, snapshot: shown),
        ]
    }
}
