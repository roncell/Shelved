import Core
import Foundation

/// Exports a library to `LibraryArchive` JSON and imports it back.
///
/// Works through the `LibraryRepository` protocol only, so it's the same
/// code for SwiftData and the in-memory fake, and tests need no files.
///
/// **Importing merges, it never deletes.** Items already in the library are
/// left exactly as they are (your current notes win over an old backup);
/// new ones are restored with their original dates. Custom shelves are
/// matched by name and created if missing.
@MainActor
public enum LibraryArchiver {
    public struct ImportSummary: Equatable, Sendable {
        public let imported: Int
        public let alreadySaved: Int
        /// Items whose ID this version can't read (e.g. from a newer source).
        public let skipped: Int
    }

    // MARK: - Export

    public static func archive(of library: any LibraryRepository, now: Date = .now) async throws -> LibraryArchive {
        let shelves = try await library.shelves()
        let byID = Dictionary(uniqueKeysWithValues: shelves.map { ($0.id, $0) })
        let items = try await library.allItems().compactMap { item -> LibraryArchive.Item? in
            guard let shelf = byID[item.shelfID] else { return nil }
            return LibraryArchive.Item(
                key: item.id.storageKey,
                kind: item.media.kind.rawValue,
                title: item.media.title,
                creators: item.media.creators.map { LibraryArchive.Creator(key: $0.id.storageKey, name: $0.name) },
                coverURL: item.media.coverURL,
                year: item.media.year,
                shelf: reference(to: shelf),
                rating: item.log.rating?.halfStars,
                review: item.log.review,
                progress: item.log.progress,
                progressTotal: item.log.progressTotal,
                startedAt: item.log.startedAt,
                finishedAt: item.log.finishedAt,
                addedAt: item.addedAt
            )
        }
        return LibraryArchive(
            version: LibraryArchive.currentVersion, exportedAt: now,
            shelves: shelves.map(reference(to:)), items: items
        )
    }

    /// Pretty-printed with sorted keys, so two exports diff cleanly.
    public nonisolated static func encode(_ archive: LibraryArchive) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    // MARK: - Import

    public nonisolated static func decode(_ data: Data) throws -> LibraryArchive {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        // Check the version first: a newer file may not decode as this version's shape.
        struct VersionOnly: Decodable { let version: Int }
        guard let version = try? decoder.decode(VersionOnly.self, from: data).version else {
            throw LibraryArchiveError.unreadable
        }
        guard version <= LibraryArchive.currentVersion else { throw LibraryArchiveError.unsupportedVersion(version) }
        do {
            return try decoder.decode(LibraryArchive.self, from: data)
        } catch {
            throw LibraryArchiveError.unreadable
        }
    }

    public static func restore(_ archive: LibraryArchive, into library: any LibraryRepository) async throws -> ImportSummary {
        var shelfIDs = try await shelfIDs(for: archive, in: library)
        var imported = 0, alreadySaved = 0, skipped = 0

        for archived in archive.items {
            guard let item = libraryItem(from: archived) else {
                skipped += 1
                continue
            }
            if try await library.item(for: item.id) != nil {
                alreadySaved += 1
                continue
            }
            let shelfID: ShelfID
            if let known = shelfIDs[archived.shelf] {
                shelfID = known
            } else {
                // An item on a shelf the archive's list didn't mention.
                shelfID = try await resolve(archived.shelf, in: library)
                shelfIDs[archived.shelf] = shelfID
            }
            try await library.restore(item, to: shelfID)
            imported += 1
        }
        return ImportSummary(imported: imported, alreadySaved: alreadySaved, skipped: skipped)
    }

    // MARK: - Helpers

    private static func reference(to shelf: ShelfSummary) -> LibraryArchive.Shelf {
        LibraryArchive.Shelf(system: shelf.system?.rawValue, name: shelf.system == nil ? shelf.name : "")
    }

    /// Every shelf the archive lists, found or created in the library.
    private static func shelfIDs(
        for archive: LibraryArchive, in library: any LibraryRepository
    ) async throws -> [LibraryArchive.Shelf: ShelfID] {
        var ids: [LibraryArchive.Shelf: ShelfID] = [:]
        for shelf in archive.shelves where ids[shelf] == nil {
            ids[shelf] = try await resolve(shelf, in: library)
        }
        return ids
    }

    private static func resolve(_ shelf: LibraryArchive.Shelf, in library: any LibraryRepository) async throws -> ShelfID {
        let existing = try await library.shelves()
        // A built-in shelf, or one this version no longer has (→ Want to Read/Watch).
        if let raw = shelf.system {
            let system = SystemShelf(rawValue: raw) ?? .wantTo
            guard let match = existing.first(where: { $0.system == system }) else { throw LibraryError.shelfNotFound }
            return match.id
        }
        if let match = existing.first(where: {
            !$0.isSystem && $0.name.localizedCaseInsensitiveCompare(shelf.name) == .orderedSame
        }) {
            return match.id
        }
        // A custom shelf named like a built-in one ("Finished", or "Terminado"
        // exported on a Spanish device): that's where its items belong.
        if let system = SystemShelf.allCases.first(where: { system in
            system.allNames.contains { $0.localizedCaseInsensitiveCompare(shelf.name) == .orderedSame }
        }), let match = existing.first(where: { $0.system == system }) {
            return match.id
        }
        do {
            return try await library.createShelf(named: shelf.name).id
        } catch LibraryError.duplicateShelfName, LibraryError.emptyShelfName {
            // e.g. a custom shelf named "Finished" from an older version.
            guard let wantTo = existing.first(where: { $0.system == .wantTo }) else { throw LibraryError.shelfNotFound }
            return wantTo.id
        }
    }

    private static func libraryItem(from archived: LibraryArchive.Item) -> LibraryItem? {
        guard let id = MediaID(storageKey: archived.key) else { return nil }
        let media = MediaItem(
            id: id,
            kind: MediaKind(rawValue: archived.kind) ?? id.kind,
            title: archived.title,
            creators: archived.creators.compactMap { creator in
                CreatorID(storageKey: creator.key).map { CreatorSummary(id: $0, name: creator.name) }
            },
            coverURL: archived.coverURL,
            year: archived.year
        )
        let log = ReadingLog(
            rating: archived.rating.flatMap(Rating.init(halfStars:)),
            review: archived.review,
            progress: archived.progress,
            progressTotal: archived.progressTotal,
            startedAt: archived.startedAt,
            finishedAt: archived.finishedAt
        )
        // The shelf ID is a placeholder: `restore(_:to:)` takes the real one.
        return LibraryItem(media: media, shelfID: ShelfID(rawValue: UUID()), shelfName: "", log: log, addedAt: archived.addedAt)
    }
}
