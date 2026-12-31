import SwiftUI
import WidgetKit

/// Nimbra's Home Screen widgets, the Mac's three: Unread, Accounts and Inbox. iOS starts this
/// program when one has to be drawn; it draws what the app wrote last (`WidgetSnapshot`).
@main
struct NimbraWidgets: WidgetBundle {
    var body: some Widget {
        UnreadWidget()
        AccountsWidget()
        InboxWidget()
    }
}

struct UnreadWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "unread", provider: SnapshotProvider(followsSun: true)) { entry in
            WidgetFrame(entry: entry, sky: true) { UnreadView(snapshot: $0, now: entry.date) }
        }
        .configurationDisplayName("Unread")
        .description("How much unread mail you have, in every account.")
        .supportedFamilies([.systemSmall])
    }
}

struct AccountsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "accounts", provider: SnapshotProvider()) { entry in
            WidgetFrame(entry: entry) { AccountsView(snapshot: $0) }
        }
        .configurationDisplayName("Accounts")
        .description("The unread mail in each of your accounts.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct InboxWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "inbox", intent: InboxOptions.self, provider: InboxProvider()) { entry in
            WidgetFrame(entry: entry, sky: entry.snapshot?.conversations.isEmpty == true) {
                InboxView(snapshot: $0, held: entry.undo, isTogether: entry.isTogether)
            }
        }
        .configurationDisplayName("Inbox")
        .description("Your newest mail, from every account.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
