import Foundation
import WidgetKit

/// Where the app writes what the widgets show, and has iOS draw them again. Tests and the demo
/// keep it in memory.
struct WidgetStore {
    var secrets: any SharedSecrets
    var reload: () -> Void

    static let system = WidgetStore(
        secrets: KeychainItems(service: WidgetSnapshot.service),
        reload: { WidgetCenter.shared.reloadAllTimelines() }
    )

    static var inMemory: WidgetStore { WidgetStore(secrets: MemorySecrets(), reload: {}) }

    var snapshot: WidgetSnapshot? { WidgetSnapshot.load(from: secrets) }

    /// Nothing when they show it already: iOS only draws a widget again so many times a day.
    func show(_ snapshot: WidgetSnapshot?) {
        guard snapshot != self.snapshot else { return }
        WidgetSnapshot.save(snapshot, to: secrets)
        reload()
    }
}
