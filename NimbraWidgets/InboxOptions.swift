import AppIntents
import WidgetKit

/// How a large Inbox widget lists the mail of several accounts, chosen on each widget (Edit
/// Widget in its menu).
nonisolated enum InboxOrder: String, AppEnum {
    case grouped, together

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Conversations"
    static let caseDisplayRepresentations: [InboxOrder: DisplayRepresentation] = [
        .grouped: "By account",
        .together: "All together",
    ]
}

struct InboxOptions: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Inbox"

    @Parameter(title: "Conversations", default: .grouped) var order: InboxOrder

    /// A medium one has no room to group anything, so nothing to choose.
    static var parameterSummary: some ParameterSummary {
        When(widgetFamily: .equalTo, .systemLarge) {
            Summary { \.$order }
        } otherwise: {
            Summary()
        }
    }
}
