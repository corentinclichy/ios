import SwiftUI

/// The kit's Account Row in Settings: the photo (28), name and address, its colour's dot,
/// and the chevron, opening its page. Signed out, it is in amber and says so, with Sign in
/// again beside it.
/// The account new messages come from is set in Composing, as on the Mac.
struct SettingsAccountRow: View {
    let account: Account
    let divider: Bool
    var isSigningIn = false
    /// Signs it in again; nil while it is signed in.
    var signIn: (() -> Void)?
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // The largest sizes put Sign in again under the address.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            NavigationLink(value: SettingsRoute.account(account.id)) { row }
                .buttonStyle(.plain)
            if let signIn { signInButton(signIn) }
        }
        .background(signIn == nil ? Color.clear : Color.accentAmber.opacity(0.14))
        .overlay(alignment: .top) {
            if divider { Divider().overlay(Color.borderSubtle) }
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            AccountAvatar(account: account, size: 28)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: account.name)
                    .nimbraText(.body)
                    .foregroundStyle(Color.textPrimary)
                if signIn == nil {
                    Text(verbatim: account.email)
                        .nimbraText(.footnote)
                        .foregroundStyle(Color.textTertiary)
                } else {
                    Text("Signed out")
                        .nimbraText(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            if signIn == nil {
                AccountColorDot(account: account)
                if account.isOff { ListRowValue(Text("Off")) }
                ListRowChevron()
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, signIn == nil ? 16 : 8)
        .padding(.vertical, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func signInButton(_ signIn: @escaping () -> Void) -> some View {
        Button(action: signIn) {
            Text("Sign in again")
                .nimbraText(.subheadMedium)
                // Dark on amber in both themes, where white would not read.
                .foregroundStyle(Color.black)
                .lineLimit(1)
                .opacity(isSigningIn ? 0 : 1)
                .overlay { if isSigningIn { ProgressView().tint(Color.black) } }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.accentAmber, in: .capsule)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .disabled(app.isSigningIn)
        .padding(.leading, dynamicTypeSize.isAccessibilitySize ? 56 : 0)
        .padding(.trailing, 16)
        .accessibilityHint(Text(verbatim: account.email))
    }
}
