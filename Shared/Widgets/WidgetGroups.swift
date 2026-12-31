import Foundation

/// How a large Inbox widget lays out the mail of several accounts: each conversation under its
/// account, and the accounts it has no room for, counted below. As the Mac's (`arranged`).
nonisolated struct WidgetGroups: Equatable, Sendable {
    nonisolated struct Group: Equatable, Sendable {
        let account: WidgetSnapshot.Account
        let conversations: [WidgetSnapshot.Conversation]
    }

    var groups: [Group] = []
    /// Those with unread mail and no conversation above.
    var rest: [WidgetSnapshot.Account] = []

    /// The most accounts with conversations under each.
    static let most = 3

    /// Nothing with one account: there is none to tell it from.
    init(_ snapshot: WidgetSnapshot, room: Int) {
        guard snapshot.accounts.count > 1 else { return }
        let ordered = snapshot.accounts.sorted {
            let (first, second) = (snapshot.newest[$0.id] ?? .distantPast, snapshot.newest[$1.id] ?? .distantPast)
            return first == second ? $0.id < $1.id : first > second
        }
        let inboxes = ordered
            .map { account in (account, snapshot.conversations.filter { $0.id.account == account.id }) }
            .filter { !$0.1.isEmpty }
            .prefix(Self.most)
        let listed = Set(inboxes.map(\.0.id))
        rest = snapshot.accounts.filter { $0.unread > 0 && !listed.contains($0.id) }

        // One each, then another each, for as long as there is room. The accounts named below
        // take the place of one.
        var left = room - (inboxes.count == Self.most && !rest.isEmpty ? 1 : 0)
        var taken = Array(repeating: 0, count: inboxes.count)
        for place in 0..<room {
            for (index, inbox) in inboxes.enumerated() where left > 0 && inbox.1.count > place {
                taken[index] += 1
                left -= 1
            }
        }
        groups = zip(inboxes, taken).map { Group(account: $0.0, conversations: Array($0.1.prefix($1))) }
    }
}
