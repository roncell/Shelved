import Core
import Foundation

/// The user's saved items and shelves. The single source of truth for "my library".
///
/// Speaks only in value types (`ShelfSummary`, `LibraryItem`), never SwiftData
/// objects, so ViewModels and views can't accidentally depend on how or where
/// data is stored. Swap SwiftData for something else and only the
/// implementation changes.
///
/// `@MainActor` because the implementation uses SwiftData's main context,
/// which belongs to the main thread. Methods are still `async`: callers
/// already `await`, so moving the store to a background `@ModelActor`
/// later wouldn't change a single call site.
@MainActor
public protocol LibraryRepository: AnyObject {
    /// System shelves first, then the user's own, in display order.
    func shelves() async throws -> [ShelfSummary]
    /// Most recently added first.
    func items(on shelf: ShelfID) async throws -> [LibraryItem]
    /// nil if the item isn't in the library. Also finds an item by an old
    /// ID recorded with `recordAlias(_:for:)`; the result carries its current ID.
    func item(for id: MediaID) async throws -> LibraryItem?
    /// Everything saved, on every shelf, most recently added first.
    /// For screens that summarize the whole library: Home, Stats, export.
    func allItems() async throws -> [LibraryItem]

    /// Adds the item to a shelf, or moves it there if it's already saved.
    /// An item is on exactly one shelf at a time.
    @discardableResult
    func save(_ media: MediaItem, to shelf: ShelfID) async throws -> LibraryItem
    /// Removes the item and its rating, review, and progress. No-op if not saved.
    func remove(_ id: MediaID) async throws
    func updateLog(_ log: ReadingLog, for id: MediaID) async throws
    /// Remembers that `alias` (an old, merged ID) now means the saved item
    /// `id`, so `item(for: alias)` finds it without asking the catalog, e.g.
    /// offline. No-op if `id` isn't saved or the two are equal.
    func recordAlias(_ alias: MediaID, for id: MediaID) async throws
    /// Writes an item exactly as given (snapshot, log, date added) onto a
    /// shelf, for importing a backup. Unlike `save`, no dates are filled in:
    /// the archive already has the user's real ones. Replaces any existing entry.
    func restore(_ item: LibraryItem, to shelf: ShelfID) async throws

    func createShelf(named name: String) async throws -> ShelfSummary
    /// Custom shelves only. Their items move to Want to Read rather than
    /// being deleted, so nobody loses their ratings by tidying shelves.
    func deleteShelf(_ id: ShelfID) async throws
}
