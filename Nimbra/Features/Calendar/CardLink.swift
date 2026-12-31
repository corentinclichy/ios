import SwiftUI

/// Something to do, in the words of an invitation's card.
struct CardLink: View {
    let title: LocalizedStringKey
    let action: () -> Void

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .nimbraText(.subheadMedium)
                .foregroundStyle(Color.accent)
                .multilineTextAlignment(.leading)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
