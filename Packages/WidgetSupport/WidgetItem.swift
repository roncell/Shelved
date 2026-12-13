import Foundation

/// One in-progress item, as the widget shows it. Already worded and
/// formatted by the app, so the widget doesn't need the domain types.
public nonisolated struct WidgetItem: Codable, Hashable, Identifiable, Sendable {
    /// The item's storage key, e.g. "openlibrary:work:OL893414W".
    public let id: String
    public let title: String
    /// "Frank Herbert", or empty.
    public let creators: String
    /// "Page 212 of 617", or nil.
    public let progress: String?
    /// 0…1 when a total is known, for a progress bar.
    public let fraction: Double?
    /// An SF Symbol for the kind: "book", "film", "tv".
    public let symbol: String
    /// The `shelved://` link that opens this item.
    public let url: URL?

    public init(id: String, title: String, creators: String, progress: String?, fraction: Double?, symbol: String, url: URL?) {
        self.id = id
        self.title = title
        self.creators = creators
        self.progress = progress
        self.fraction = fraction
        self.symbol = symbol
        self.url = url
    }
}
