import WidgetKit

/// The entries of a widget: the app has it drawn again when what it shows changes.
nonisolated struct SnapshotProvider: TimelineProvider {
    var followsSun = false

    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: .madeUp)
    }

    /// The gallery shows made-up mail: looking at it never has iOS keep a picture of the user's.
    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : SnapshotEntry.timeline(followsSun: false)[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        completion(Timeline(entries: SnapshotEntry.timeline(followsSun: followsSun), policy: followsSun ? .atEnd : .never))
    }
}

/// The same, for the Inbox widget and its choice.
nonisolated struct InboxProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: .madeUp)
    }

    func snapshot(for options: InboxOptions, in context: Context) async -> SnapshotEntry {
        chosen(options, context.isPreview ? placeholder(in: context) : SnapshotEntry.timeline(followsSun: false)[0])
    }

    func timeline(for options: InboxOptions, in context: Context) async -> Timeline<SnapshotEntry> {
        Timeline(entries: SnapshotEntry.timeline(followsSun: false).map { chosen(options, $0) }, policy: .never)
    }

    private func chosen(_ options: InboxOptions, _ entry: SnapshotEntry) -> SnapshotEntry {
        var entry = entry
        entry.isTogether = options.order == .together
        return entry
    }
}
