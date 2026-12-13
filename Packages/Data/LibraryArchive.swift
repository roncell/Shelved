import Core
import Foundation

/// The JSON shape of an exported library: what Settings → Export writes.
///
/// A DTO, like the API ones: it's a file format other versions of the app
/// will read, so it's versioned and kept apart from the domain types. The
/// domain can change; this changes only with `version`.
///
/// IDs are the same storage keys the database uses ("openlibrary:work:OL…"),
/// and shelves are referenced by name, since IDs differ between installs.
public nonisolated struct LibraryArchive: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public struct Shelf: Codable, Hashable, Sendable {
        /// `SystemShelf.rawValue` for built-in shelves, nil for the user's own.
        public var system: String?
        /// The user's name for a custom shelf. Ignored for built-in ones.
        public var name: String
    }

    public struct Creator: Codable, Equatable, Sendable {
        public var key: String
        public var name: String
    }

    public struct Item: Codable, Equatable, Sendable {
        public var key: String
        public var kind: String
        public var title: String
        public var creators: [Creator]
        public var coverURL: URL?
        public var year: Int?
        public var shelf: Shelf
        /// Half stars, 1–10, like `Rating.halfStars`.
        public var rating: Int?
        public var review: String
        public var progress: Int?
        public var progressTotal: Int?
        public var startedAt: Date?
        public var finishedAt: Date?
        public var addedAt: Date
    }

    public var version: Int
    public var exportedAt: Date
    /// Every shelf, including empty custom ones, so they survive a round trip.
    public var shelves: [Shelf]
    public var items: [Item]
}
