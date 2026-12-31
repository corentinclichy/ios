import SwiftUI
import WidgetKit

/// How much is unread, under the sun at this time of day.
struct UnreadView: View {
    let snapshot: WidgetSnapshot
    let now: Date

    private var isNone: Bool { snapshot.unread == 0 }

    /// What follows the number, in agreement with it ("1 non lu", "2 non lus"); the plain
    /// "unread" where a language says the number last.
    private var word: String {
        let whole = String(localized: "\(snapshot.unread) unread")
        let number = snapshot.unread.formatted()
        guard whole.hasPrefix(number) else { return String(localized: "Unread").lowercased() }
        return whole.dropFirst(number.count).trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            if isNone {
                Text(verbatim: "Inbox Zero.")
                    .font(.nimbra(17, bold: true))
                    .foregroundStyle(Ink.onSky)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(snapshot.unread, format: .number)
                        .font(.nimbra(38, bold: true))
                        .monospacedDigit()
                        .foregroundStyle(Ink.onSky)
                        .contentTransition(.numericText())
                    Text(verbatim: word)
                        .font(.nimbra(14))
                        .foregroundStyle(Ink.onSkySecond)
                }
                .minimumScaleFactor(0.5)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background { WidgetDay(now: now).padding(-16) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isNone ? Text(verbatim: "Inbox Zero.") : Text("\(snapshot.unread) unread"))
    }
}
