import AppIntents
import WidgetKit

/// What is chosen on a widget.
nonisolated protocol WidgetOptions: WidgetConfigurationIntent {
    var space: WidgetSpace? { get }
    var isTogether: Bool { get }
}

/// Those of the Unread and Accounts widgets.
struct SpaceOptions: WidgetOptions {
    static let title: LocalizedStringResource = "Space"

    @Parameter(title: "Space") var space: WidgetSpace?

    var isTogether: Bool { false }

    static var parameterSummary: some ParameterSummary { Summary { \.$space } }
}
