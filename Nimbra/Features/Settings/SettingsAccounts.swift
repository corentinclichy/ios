import AuthenticationServices
import SwiftUI

/// Settings' accounts: Add beside the title, a row for each, and their Spaces and order.
struct SettingsAccounts: View {
    @Environment(AppModel.self) private var app
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    /// The account whose password is asked for.
    @State private var asking: Account?
    /// The account whose provider's page is up.
    @State private var signingIn: Account.ID?

    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            SectionHeader("ACCOUNTS")
            Button(action: app.addAccountFromSettings) {
                HStack(spacing: 5) {
                    Icon(.plus, size: 16)
                    Text("Add").nimbraText(.subheadMedium)
                }
                .foregroundStyle(Color.accent)
                // 44 pt to the finger, without a taller title.
                .padding(.vertical, 12)
                .padding(.leading, 12)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.vertical, -12)
            .padding(.trailing, 4)
            .accessibilityLabel(Text("Add account"))
        }
        GroupCard {
            ForEach(Array(app.allAccounts.enumerated()), id: \.element.id) { index, account in
                SettingsAccountRow(
                    account: account, divider: index > 0, isSigningIn: signingIn == account.id,
                    signIn: app.needsSignIn(account) ? { signIn(account) } : nil
                )
            }
            NavigationLink(value: SettingsRoute.spaces) {
                ListRow(SpacesSettingsView.title(orders: app.allAccounts.count > 1), icon: .layers, divider: !app.allAccounts.isEmpty, iconSlot: 28) {
                    if app.hasSpaces { ListRowValue(Text(app.spaces.count, format: .number)) }
                    ListRowChevron()
                }
            }
            .buttonStyle(.plain)
        }
        .animation(.smooth, value: app.signedOut)
        .sheet(item: $asking) { ReconnectSignInSheet(account: $0) }
    }

    /// As the account's own page signs it in again: its provider's page, or its password.
    private func signIn(_ account: Account) {
        guard let provider = account.provider else {
            asking = account
            return
        }
        signingIn = account.id
        Task {
            await app.signIn(with: provider, again: account.id, authenticate: webAuthenticationSession.authenticator)
            signingIn = nil
        }
    }
}
