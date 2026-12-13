import Core
import Data
import Foundation
import SwiftData

/// `LibraryRepository` backed by SwiftData.
///
/// The only file that turns `@Model` objects into domain values and back.
/// Methods are synchronous: they satisfy the protocol's `async` requirements
/// (a sync function can always stand in for an async one), and the main
/// context does its work on the main thread anyway.
@MainActor
public final class SwiftDataLibraryRepository: LibraryRepository {
    private let container: ModelContainer
    private let context: ModelContext
    private let now: () -> Date

    /// - Parameter now: injectable so tests can check automatic dates exactly.
    public init(container: ModelContainer, now: @escaping () -> Date = { .now }) throws {
        self.container = container
        self.context = container.mainContext
        self.now = now
        try retireRemovedSystemShelves()
        try ensureSystemShelves()
    }

    /// A throwaway store for tests and previews.
    public static func inMemory(now: @escaping () -> Date = { .now }) throws -> SwiftDataLibraryRepository {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: Shelf.self, LibraryEntry.self, configurations: configuration)
        return try SwiftDataLibraryRepository(container: container, now: now)
    }

    /// The app's on-disk library. Called once, by `Dependencies.live()`;
    /// two repositories on the same store would each keep their own context.
    ///
    /// Throws when the store won't open (most likely a model change without
    /// a migration). The caller decides what happens next, because only it
    /// can tell the user; see `Dependencies.live()`.
    public static func onDisk() throws -> SwiftDataLibraryRepository {
        let container = try ModelContainer(for: Shelf.self, LibraryEntry.self)
        return try SwiftDataLibraryRepository(container: container)
    }

    // MARK: - Reads

    public func shelves() throws -> [ShelfSummary] {
        let descriptor = FetchDescriptor<Shelf>(sortBy: [SortDescriptor(\.sortOrder)])
        return try context.fetch(descriptor).map(Self.summary(from:))
    }

    public func items(on shelfID: ShelfID) throws -> [LibraryItem] {
        let shelf = try fetchShelf(shelfID)
        return (shelf.entries ?? [])
            .sorted { $0.addedAt > $1.addedAt }
            .compactMap(Self.item(from:))
    }

    public func item(for id: MediaID) throws -> LibraryItem? {
        try (fetchEntry(id) ?? fetchEntry(alias: id)).flatMap(Self.item(from:))
    }

    public func allItems() throws -> [LibraryItem] {
        let descriptor = FetchDescriptor<LibraryEntry>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)])
        return try context.fetch(descriptor).compactMap(Self.item(from:))
    }

    // MARK: - Writes

    @discardableResult
    public func save(_ media: MediaItem, to shelfID: ShelfID) throws -> LibraryItem {
        let shelf = try fetchShelf(shelfID)

        let entry: LibraryEntry
        if let existing = try fetchEntry(media.id) {
            entry = existing
        } else {
            entry = LibraryEntry(mediaKey: media.id.storageKey)
            entry.addedAt = now()
            context.insert(entry)
        }

        // Refresh the snapshot every time: the title or cover may have
        // been corrected on Open Library since it was first saved.
        Self.apply(media, to: entry)

        entry.shelf = shelf
        let system = shelf.systemKind.flatMap(SystemShelf.init(rawValue:))
        Self.apply(Self.log(from: entry).movedTo(system, at: now()), to: entry)

        try context.save()
        guard let item = Self.item(from: entry) else { throw LibraryError.itemNotFound }
        return item
    }

    public func restore(_ item: LibraryItem, to shelfID: ShelfID) throws {
        let shelf = try fetchShelf(shelfID)
        let entry: LibraryEntry
        if let existing = try fetchEntry(item.id) {
            entry = existing
        } else {
            entry = LibraryEntry(mediaKey: item.id.storageKey)
            context.insert(entry)
        }
        Self.apply(item.media, to: entry)
        Self.apply(item.log, to: entry)
        entry.addedAt = item.addedAt
        entry.shelf = shelf
        try context.save()
    }

    public func remove(_ id: MediaID) throws {
        guard let entry = try fetchEntry(id) else { return }
        context.delete(entry)
        try context.save()
    }

    public func recordAlias(_ alias: MediaID, for id: MediaID) throws {
        guard alias != id, let entry = try fetchEntry(id), !entry.aliasKeys.contains(alias.storageKey) else { return }
        entry.aliasKeys.append(alias.storageKey)
        try context.save()
    }

    public func updateLog(_ log: ReadingLog, for id: MediaID) throws {
        guard let entry = try fetchEntry(id) else { throw LibraryError.itemNotFound }
        Self.apply(log, to: entry)
        try context.save()
    }

    public func createShelf(named rawName: String) throws -> ShelfSummary {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw LibraryError.emptyShelfName }

        // Compare against display names, so "finished" clashes with the built-in
        // "Finished", including every per-kind name ("Want to Watch").
        let takenNames = try shelves().map(\.name) + SystemShelf.allCases.flatMap(\.allNames)
        guard !takenNames.contains(where: { $0.localizedCaseInsensitiveCompare(name) == .orderedSame }) else {
            throw LibraryError.duplicateShelfName
        }

        let nextOrder = (try context.fetch(FetchDescriptor<Shelf>()).map(\.sortOrder).max() ?? -1) + 1
        let shelf = Shelf(name: name, system: nil, sortOrder: nextOrder)
        context.insert(shelf)
        try context.save()
        return Self.summary(from: shelf)
    }

    public func deleteShelf(_ id: ShelfID) throws {
        let shelf = try fetchShelf(id)
        guard shelf.systemKind == nil else { throw LibraryError.cannotDeleteSystemShelf }

        let wantTo = try fetchSystemShelf(.wantTo)
        for entry in shelf.entries ?? [] {
            entry.shelf = wantTo
        }
        context.delete(shelf)
        try context.save()
    }

    // MARK: - Helpers

    /// Makes the built-in shelves exactly one each, under their fixed IDs
    /// (`SystemShelf.id`). Safe to run on every launch, and it covers three
    /// cases:
    /// - a missing shelf (first launch, or one added in a future version) is created;
    /// - a store from before fixed IDs has its random ones rewritten;
    /// - duplicates, which sync will produce when two devices each created
    ///   Want to Read, are merged: entries move to the kept shelf, nothing is lost.
    private func ensureSystemShelves() throws {
        let all = try context.fetch(FetchDescriptor<Shelf>(sortBy: [SortDescriptor(\.sortOrder)]))
        var changed = false
        for (index, system) in SystemShelf.allCases.enumerated() {
            let copies = all.filter { $0.systemKind == system.rawValue }
            guard let kept = copies.first(where: { $0.shelfID == system.id.rawValue }) ?? copies.first else {
                context.insert(Shelf(name: "", system: system, sortOrder: index))
                changed = true
                continue
            }
            if kept.shelfID != system.id.rawValue {
                kept.shelfID = system.id.rawValue
                changed = true
            }
            for duplicate in copies where duplicate !== kept {
                for entry in duplicate.entries ?? [] {
                    entry.shelf = kept
                }
                context.delete(duplicate)
                changed = true
            }
        }
        if changed { try context.save() }
    }

    /// Handles rows whose `systemKind` this version no longer knows, such as
    /// "abandoned" (removed after Phase 4). An empty one is deleted; one with
    /// items becomes a custom shelf under its old name, so nothing the user
    /// saved is moved or lost. They can delete it like any other shelf.
    private func retireRemovedSystemShelves() throws {
        let retired = try context.fetch(FetchDescriptor<Shelf>()).filter { shelf in
            guard let kind = shelf.systemKind else { return false }
            return SystemShelf(rawValue: kind) == nil
        }
        guard !retired.isEmpty else { return }
        for shelf in retired {
            if shelf.entries?.isEmpty ?? true {
                context.delete(shelf)
            } else {
                shelf.name = Self.legacyName(forSystemKind: shelf.systemKind)
                shelf.systemKind = nil
            }
        }
        try context.save()
    }

    private static func legacyName(forSystemKind kind: String?) -> String {
        switch kind {
        case "abandoned": String(localized: "Abandoned")
        default: kind ?? ""
        }
    }

    private func fetchShelf(_ id: ShelfID) throws -> Shelf {
        // #Predicate can't reach into `id.rawValue`; copy it to a local first.
        let uuid = id.rawValue
        var descriptor = FetchDescriptor<Shelf>(predicate: #Predicate { $0.shelfID == uuid })
        descriptor.fetchLimit = 1
        guard let shelf = try context.fetch(descriptor).first else { throw LibraryError.shelfNotFound }
        return shelf
    }

    private func fetchSystemShelf(_ system: SystemShelf) throws -> Shelf {
        // A handful of rows at most, so filtering in memory is simpler than an
        // optional-String predicate.
        guard let shelf = try context.fetch(FetchDescriptor<Shelf>())
            .first(where: { $0.systemKind == system.rawValue })
        else { throw LibraryError.shelfNotFound }
        return shelf
    }

    private func fetchEntry(_ id: MediaID) throws -> LibraryEntry? {
        let key = id.storageKey
        var descriptor = FetchDescriptor<LibraryEntry>(predicate: #Predicate { $0.mediaKey == key })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Filtered in memory: `#Predicate` can't search inside a stored array,
    /// and this only runs when the direct lookup missed. A library is a few
    /// hundred rows.
    private func fetchEntry(alias: MediaID) throws -> LibraryEntry? {
        let key = alias.storageKey
        return try context.fetch(FetchDescriptor<LibraryEntry>()).first { $0.aliasKeys.contains(key) }
    }

    // MARK: - Mapping (@Model ↔ domain)

    private static func summary(from shelf: Shelf) -> ShelfSummary {
        let system = shelf.systemKind.flatMap(SystemShelf.init(rawValue:))
        return ShelfSummary(
            id: ShelfID(rawValue: shelf.shelfID),
            name: system?.name ?? shelf.name,
            system: system,
            itemCount: shelf.entries?.count ?? 0
        )
    }

    /// nil for rows we can't show: an unknown ID format (e.g. written by a
    /// newer app version) or an entry that somehow lost its shelf.
    private static func item(from entry: LibraryEntry) -> LibraryItem? {
        guard let id = MediaID(storageKey: entry.mediaKey), let shelf = entry.shelf else { return nil }

        let creators = zip(entry.creatorKeys, entry.creatorNames).compactMap { key, name in
            CreatorID(storageKey: key).map { CreatorSummary(id: $0, name: name) }
        }
        let media = MediaItem(
            id: id,
            kind: MediaKind(rawValue: entry.kindRaw) ?? .book,
            title: entry.title,
            creators: creators,
            coverURL: entry.coverURL,
            year: entry.year
        )
        let shelfSummary = summary(from: shelf)
        return LibraryItem(
            media: media,
            shelfID: shelfSummary.id,
            shelfName: shelfSummary.name,
            log: log(from: entry),
            addedAt: entry.addedAt
        )
    }

    private static func log(from entry: LibraryEntry) -> ReadingLog {
        ReadingLog(
            rating: entry.ratingHalfStars.flatMap(Rating.init(halfStars:)),
            review: entry.review ?? "",
            progress: entry.progress,
            progressTotal: entry.progressTotal,
            startedAt: entry.startedAt,
            finishedAt: entry.finishedAt
        )
    }

    private static func apply(_ media: MediaItem, to entry: LibraryEntry) {
        entry.kindRaw = media.kind.rawValue
        entry.title = media.title
        // Keep saved details the new snapshot lacks (see `MediaItem.snapshot(over:)`).
        if !media.creators.isEmpty {
            entry.creatorKeys = media.creators.map(\.id.storageKey)
            entry.creatorNames = media.creators.map(\.name)
        }
        entry.coverURL = media.coverURL ?? entry.coverURL
        entry.year = media.year ?? entry.year
    }

    private static func apply(_ log: ReadingLog, to entry: LibraryEntry) {
        let review = log.review.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.ratingHalfStars = log.rating?.halfStars
        entry.review = review.isEmpty ? nil : review
        entry.progress = log.progress
        entry.progressTotal = log.progressTotal
        entry.startedAt = log.startedAt
        entry.finishedAt = log.finishedAt
    }
}
