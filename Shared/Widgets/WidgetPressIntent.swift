import AppIntents

/// Done, or its Undo, tapped on a conversation in the Inbox widget. It is in both the app and
/// the widgets, and runs in the app, which iOS starts in the background for it: only the app
/// has the mail. `LiveActivityIntent` is what asks for that before iOS 27, Live Activity or
/// not. Not offered in Shortcuts or Spotlight.
struct WidgetPressIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Done"
    static let isDiscoverable = false

    // Only Xcode 27 knows it (Swift 6.4): built with an earlier one, the protocol is enough.
    #if compiler(>=6.4)
    @available(iOS 27.0, *)
    static var allowedExecutionTargets: IntentExecutionTargets { .main }
    #endif

    @Parameter(title: "Undo") var undoes: Bool
    @Parameter(title: "Account") var account: String
    @Parameter(title: "Inbox") var thread: String

    init() {}

    init(_ id: WidgetSnapshot.Conversation.ID, undoes: Bool = false) {
        self.undoes = undoes
        account = id.account
        thread = id.thread
    }

    /// What the app does with it, set as it starts.
    @MainActor static var pressed: (@MainActor @Sendable (WidgetSnapshot.Conversation.ID, _ undoes: Bool) async -> Void)?

    /// iOS draws the widget again once this returns.
    @MainActor func perform() async throws -> some IntentResult {
        await Self.pressed?(WidgetSnapshot.Conversation.ID(account: account, thread: thread), undoes)
        return .result()
    }
}
