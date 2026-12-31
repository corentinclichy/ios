import NimbraCore
import SwiftUI

/// 08 · Settings · Appearance: the theme (this iPhone's, light or dark, for the whole app)
/// and its colours, what Inbox zero shows (the sun and the moon, or Classic), the size of
/// mail text, the side of the bar's Spaces button and senders' pictures.
struct AppearanceSettingsView: View {
    @Environment(AppModel.self) private var app
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @AppStorage(ThemeColors.key) private var colors = ThemeColors.nimbra
    @AppStorage(InboxZeroLook.key) private var inboxZero = InboxZeroLook.byDefault
    @AppStorage(SpaceButtonSide.key) private var spaceButtonSide = SpaceButtonSide.byDefault

    var body: some View {
        SettingsScreen(title: Text("Appearance")) {
            SectionHeader("THEME")
            SegmentedControl(options: Appearance.allCases, selection: $appearance) { Text($0.label) }
            GroupFootnote("System follows your iPhone.")

            SectionHeader("COLORS")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14) {
                ForEach(ThemeColors.allCases) { theme in
                    ThemeTile(colors: theme, sides: sides, isSelected: theme == colors) { colors = theme }
                }
            }
            GroupFootnote("Each comes in light and dark, as Theme picks.")

            SectionHeader("INBOX ZERO")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 14) {
                ForEach(InboxZeroLook.allCases) { look in
                    InboxZeroTile(look: look, isSelected: look == inboxZero) { inboxZero = look }
                }
            }

            SectionHeader("LAYOUT")
            GroupCard {
                SettingsMenuRow(
                    title: Text("Mail text size"), icon: .type, divider: false,
                    options: TextSize.allCases, selection: app.preference(\.textSize)
                ) { Text($0.label) }
                if hasSpaceButton {
                    SettingsMenuRow(
                        title: Text("Spaces button", comment: "Settings › Appearance: which side of the bar the round button for the Spaces is on, Left or Right."), icon: .layers,
                        options: SpaceButtonSide.allCases, selection: $spaceButtonSide
                    ) { Text($0.label) }
                }
                NavigationLink(value: SettingsRoute.profilePictures) {
                    ListRow(Text("Profile Pictures"), icon: .user) {
                        if !app.avatarSources.isEmpty {
                            ListRowValue(app.avatarSources.contains(where: \.enabled) ? Text("On") : Text("Off"))
                        }
                        ListRowChevron()
                    }
                }
                .buttonStyle(.plain)
            }
            // The size applies to the text of emails only: the rest of the app follows
            // Dynamic Type.
            GroupFootnote("Text size is for the text of emails.")
        }
    }

    /// The iPhone's bar has its round button (`MainTabView`).
    private var hasSpaceButton: Bool {
        UIDevice.current.userInterfaceIdiom == .phone && (app.hasSpaces || app.accounts.count > 1)
    }

    /// The sides each colour tile shows: both while Theme follows the iPhone.
    private var sides: [Bool] {
        switch appearance {
        case .system: [false, true]
        case .light: [false]
        case .dark: [true]
        }
    }
}
