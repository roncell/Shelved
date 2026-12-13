import Foundation

/// What the app hands the widget: the items in progress, newest first.
///
/// The widget runs in its own process and can't call the app. Instead of
/// sharing the SwiftData store (two processes writing one database, plus
/// migrations in both), the app writes this small JSON file to a shared App
/// Group folder whenever the library changes, and the widget reads it.
public nonisolated struct WidgetSnapshot: Codable, Equatable, Sendable {
    public let generatedAt: Date
    public let items: [WidgetItem]

    public init(generatedAt: Date, items: [WidgetItem]) {
        self.generatedAt = generatedAt
        self.items = items
    }
}
