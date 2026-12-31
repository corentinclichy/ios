import Foundation
import NimbraCore

/// The Home Screen widgets, as the Mac's: unread mail, the accounts, and the newest mail of
/// every inbox. The app writes what they show (`WidgetSnapshot`) each time the badge is set
/// again, and as it leaves the screen; they never run the engine. Like the badge, they leave
/// out muted accounts, and those of a Space kept off it unless they are set to that Space.
extension AppModel {
    /// The most conversations kept of each account: a large widget's, and the next one.
    nonisolated private static let widgetRows = 7

    // MARK: What they show

    /// Writes what the widgets show now, from the device. Disk.
    func updateWidgets() async {
        guard host != nil else { return }
        guard !accounts.isEmpty else {
            // Not while they are still being listed.
            if phase == .welcome { widgetStore.show(nil) }
            return
        }
        widgetRevision += 1
        let revision = widgetRevision
        let counted = accounts.filter { account in
            notifies(account.id) && !account.isOff && !signedOut.contains(account.id)
        }
        let ids = counted.map(\.id)
        guard let kept = await engine(work: { WidgetMail(engine: $0, accounts: ids, most: Self.widgetRows) }), revision == widgetRevision else { return }

        let before = widgetStore.snapshot
        var rows: [WidgetSnapshot.Conversation] = []
        var isListed = counted.isEmpty
        for id in ids {
            // Listed one by one, messages are not kept on the device: as shown last.
            if listsMessages(.inbox) {
                let shown = (listings[ListingKey(account: id, mailbox: .inbox)] ?? listings[.allInboxes])?.threads.filter { $0.id.account == id }
                rows += shown?.prefix(Self.widgetRows).map { Self.widgetRow($0, sealed: kept.mayDecrypt.contains(id), color: nil) }
                    ?? before?.conversations.filter { $0.id.account == id } ?? []
                isListed = isListed || shown != nil || before != nil
            } else {
                let mail = kept.rows[id] ?? []
                rows += mail.map { Self.widgetRow(MailThread(row: $0.row, account: id), sealed: $0.isWithheld, color: $0.color) }
                isListed = isListed || !mail.isEmpty || firstSyncStore.hasLoaded(id)
            }
        }
        // An inbox still on its way for the first time is not an empty one.
        guard isListed else { return widgetStore.show(nil) }

        let names = WidgetAccountNames.of(counted.map { ($0.nickname, $0.email) })
        var snapshot = WidgetSnapshot()
        snapshot.accounts = zip(counted, names).map { account, name in
            WidgetSnapshot.Account(
                id: account.id, name: distinctName(account), short: name.short, letter: name.letter,
                unread: kept.unread[account.id] ?? 0, color: accountStripe(account.id),
                space: space(of: account.id)?.id, isAside: space(of: account.id).map { $0.muted || $0.hiddenFromBadge } ?? false
            )
        }
        snapshot.spaces = spaces.map { WidgetSnapshot.Space(id: $0.id, name: $0.name, icon: $0.icon, color: $0.color) }
        snapshot.unread = kept.badge ?? snapshot.accounts.reduce(0) { $0 + ($1.isAside ? 0 : $1.unread) }
        snapshot.conversations = rows.sorted { $0.date > $1.date }
        snapshot.newest = before?.newest.filter { ids.contains($0.key) } ?? [:]
        for row in rows { snapshot.newest[row.id.account] = max(row.date, snapshot.newest[row.id.account] ?? .distantPast) }
        // On its way to the server: not back in between.
        for held in widgetPressesUnderWay where snapshot.conversations.contains(where: { $0.id == held.id }) {
            snapshot = snapshot.without(held.id, isUnread: held.isUnread)
        }
        // Read again, as a button may have been tapped meanwhile; gone once the conversation
        // is (archived elsewhere), so that it is not counted twice.
        snapshot.held = widgetStore.snapshot?.held.flatMap { held in
            snapshot.conversations.contains { $0.id == held.id } ? held : nil
        }
        widgetStore.show(snapshot)
    }

    /// In the background: brings up to date the inboxes a check found changed and nothing
    /// listed again since, so that the widgets have the new mail also without notifications.
    /// Network, only for those.
    func listChangedInboxes() async {
        for account in accounts.map(\.id) {
            guard !Task.isCancelled else { return }
            guard let changed = inboxChangedSince[account], (inboxCurrentSince[account] ?? .distantPast) < changed else { continue }
            if let key = shownInbox(of: account) { await refresh(key) }
        }
    }

    private static func widgetRow(_ thread: MailThread, sealed: Bool, color: String?) -> WidgetSnapshot.Conversation {
        let sender = thread.shownSender(drafts: false)
        let person = thread.sender ?? Person(name: sender, email: "")
        let stops = color.flatMap(Tone.stops(picked:)) ?? person.tone.stops
        return WidgetSnapshot.Conversation(
            id: .init(account: thread.id.account, thread: thread.id.thread), sender: sender,
            subject: sealed ? "" : thread.shownSubject, date: thread.date, isUnread: thread.isUnread,
            initials: person.initials, tone: [stops.top, stops.bottom].map { String(format: "#%06x", $0) }
        )
    }

    // MARK: Done and Undo

    /// Done on a conversation of the Inbox widget, or its Undo. It leaves the widget at once,
    /// and is archived a little later (`WidgetSnapshot.Held`), or as another is done: once an
    /// archived conversation has moved on the server, bringing it back can fail. iOS started
    /// the app for it, or not; it is kept with what the widgets show, so an app that iOS ends
    /// meanwhile does it the next time it runs.
    func widgetPressed(_ id: WidgetSnapshot.Conversation.ID, undoes: Bool) async {
        guard var snapshot = widgetStore.snapshot else { return }
        if undoes {
            guard snapshot.held?.id == id else { return }
            snapshot.held = nil
            widgetStore.show(snapshot)
            return
        }
        guard snapshot.held?.id != id, let row = snapshot.conversations.first(where: { $0.id == id }) else { return }
        // Undo is for the last one.
        let before = snapshot.held
        if let before {
            snapshot = snapshot.without(before.id, isUnread: before.isUnread)
            widgetPressesUnderWay.append(before)
        }
        let held = WidgetSnapshot.Held(id: id, sender: row.sender, isUnread: row.isUnread, since: clock.now())
        snapshot.held = held
        widgetStore.show(snapshot)

        let task = BackgroundTaskToken(name: "Finishing what a widget asked")
        Task {
            if let before { await archive(before) }
            try? await clock.sleep(.seconds(WidgetSnapshot.Held.lasts))
            if widgetStore.snapshot?.held == held { await carryOutPress() }
            task.end()
        }
    }

    /// Does what is still held now: its time is over, or the app is in front.
    func carryOutPress() async {
        guard var snapshot = widgetStore.snapshot, let held = snapshot.held else { return }
        snapshot = snapshot.without(held.id, isUnread: held.isUnread)
        snapshot.held = nil
        widgetPressesUnderWay.append(held)
        widgetStore.show(snapshot)
        await archive(held)
    }

    /// Does what an app that iOS ended left held, once nothing offers its Undo any more.
    func carryOutLeftPress() async {
        guard let held = widgetStore.snapshot?.held, clock.now().timeIntervalSince(held.since) > WidgetSnapshot.Held.lasts else { return }
        await carryOutPress()
    }

    /// As Done on a notification (`answerNotification`). Refused, the conversation is back in
    /// the widget.
    private func archive(_ held: WidgetSnapshot.Held) async {
        let id = MailThread.ID(account: held.id.account, thread: held.id.thread)
        do throws(MailError) { try await openEngine() } catch {
            // The Keychain is still locked, say: held again, for the next time.
            widgetPressesUnderWay.removeAll { $0 == held }
            if var snapshot = widgetStore.snapshot, snapshot.held == nil {
                snapshot.held = held
                widgetStore.show(snapshot)
            }
            return
        }
        if accounts.isEmpty { await reloadAccounts() }
        let outcome = await engine(for: id.account) { engine in
            _ = try? engine.wakeDue(accountId: id.account)
            return try engine.apply(accountId: id.account, threadId: id.thread, action: .done)
        }
        if outcome != nil {
            remove(id)
            // Sets the badge again, and so the widgets.
            await withdrawNotifications(of: [id])
            widgetPressesUnderWay.removeAll { $0 == held }
        } else {
            widgetPressesUnderWay.removeAll { $0 == held }
            await updateWidgets()
        }
        await flush()
    }

    // MARK: Links

    /// A tap on a widget: the inbox, an account's, or a conversation, with a reply begun when
    /// it says so, unless a message is being written already.
    func openWidgetLink(_ url: URL) {
        openingLink?.cancel()
        openingLink = nil
        guard phase != .launching else {
            waitingLink = url
            return
        }
        waitingLink = nil
        guard phase == .signedIn, let link = WidgetLink(url) else { return }
        openingLink = Task {
            switch link {
            case .inbox: break
            case .space(let id):
                guard hasSpaces, spaces.contains(where: { $0.id == id }) else { return }
                await switchSpace(id)
                guard !Task.isCancelled else { return }
                isSearching = false
                showsSettings = false
            case .account(let id):
                guard accounts.contains(where: { $0.id == id }) else { return }
                await showSpace(of: id)
                guard !Task.isCancelled else { return }
                isSearching = false
                showsSettings = false
                showAccount(id)
            case .conversation(let id, let replies):
                guard accounts.contains(where: { $0.id == id.account }) else { return }
                let thread = MailThread.ID(account: id.account, thread: id.thread)
                await openLinked(thread)
                guard replies, !Task.isCancelled, composer == nil else { return }
                await startAnswer(.reply, to: thread)
            }
        }
    }
}

/// The mail the widgets show, as the device keeps it. Disk.
private nonisolated struct WidgetMail: Sendable {
    nonisolated struct Row: Sendable {
        let row: NimbraCore.ThreadRow
        /// What the list says of it may have been decrypted: as in a notification
        /// (`MailNotification.withholding`), only who wrote it shows.
        let isWithheld: Bool
        /// The colour picked behind the sender's initials.
        let color: String?
    }

    var rows: [Account.ID: [Row]] = [:]
    var unread: [Account.ID: Int] = [:]
    /// The accounts with a key or a certificate, whose mail may have been decrypted.
    var mayDecrypt: Set<Account.ID> = []
    /// The app icon's number; nil when it is off, and counts nothing.
    var badge: Int?

    init(engine: any MailEngine, accounts: [Account.ID], most: Int) {
        if engine.preferences().badge { badge = (try? engine.badgeCount()).map(Int.init) }
        for id in accounts {
            // A key that cannot be read may be there.
            let hasKey = (try? engine.openpgpKey(accountId: id) != nil || engine.smimeCertificate(accountId: id) != nil) ?? true
            if hasKey { mayDecrypt.insert(id) }
            unread[id] = (try? engine.cachedCounts(accountId: id))?.first { $0.labelId == "INBOX" }.map { Int($0.unread) } ?? 0
            rows[id] = (try? engine.cachedThreads(accountId: id, mailbox: .inbox))?.prefix(most).map { row in
                let isWithheld = hasKey && MailNotification.Reading((try? engine.cachedThread(accountId: id, threadId: row.id)) ?? nil) != .clear
                return Row(row: row, isWithheld: isWithheld, color: row.senderAddress.flatMap { engine.avatarColor(address: $0) })
            }
        }
    }
}
