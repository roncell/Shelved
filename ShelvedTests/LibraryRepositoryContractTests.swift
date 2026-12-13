import Foundation
import Testing
@testable import Core
@testable import Data
@testable import Persistence

/// The behavior every `LibraryRepository` must have, run against each one.
///
/// Feature previews use `InMemoryLibraryRepository` because features can't
/// import SwiftData. A fake that drifts from the real thing makes previews
/// lie, so both run the same checks. Swift Testing's `arguments:` turns
/// each test into one case per implementation.
@MainActor
struct LibraryRepositoryContractTests {
    enum Implementation: String, CaseIterable, CustomTestStringConvertible {
        case swiftData, inMemory

        var testDescription: String { rawValue }

        @MainActor func make(now: @escaping () -> Date) throws -> any LibraryRepository {
            switch self {
            case .swiftData: try SwiftDataLibraryRepository.inMemory(now: now)
            case .inMemory: InMemoryLibraryRepository(now: now)
            }
        }

        @MainActor func make(now: Date) throws -> any LibraryRepository {
            try make(now: { now })
        }
    }

    private let now = Date(timeIntervalSince1970: 1_700_000_000)
    private let dune = PreviewCatalog.items[0]

    private func shelf(_ system: SystemShelf, in library: any LibraryRepository) async throws -> ShelfSummary {
        try #require(try await library.shelves().first { $0.system == system })
    }

    @Test(arguments: Implementation.allCases)
    func startsWithSystemShelvesInOrder(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        #expect(try await library.shelves().compactMap(\.system) == SystemShelf.allCases)
    }

    @Test(arguments: Implementation.allCases)
    func aliasFindsTheSavedItem(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        let stale = MediaID.openLibraryWork("OL893415W")
        try await library.save(dune, to: try await shelf(.wantTo, in: library).id)

        try await library.recordAlias(stale, for: dune.id)

        #expect(try await library.item(for: stale)?.id == dune.id)
    }

    @Test(arguments: Implementation.allCases)
    func aliasGoesAwayWithItsItem(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        let stale = MediaID.openLibraryWork("OL893415W")
        try await library.recordAlias(stale, for: dune.id)   // not saved yet: ignored
        #expect(try await library.item(for: stale) == nil)

        try await library.save(dune, to: try await shelf(.wantTo, in: library).id)
        try await library.recordAlias(stale, for: dune.id)
        try await library.remove(dune.id)

        #expect(try await library.item(for: stale) == nil)
    }

    /// Same IDs on every device (and in previews), so synced libraries and shelf links agree.
    @Test(arguments: Implementation.allCases)
    func systemShelvesUseFixedIDs(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        for system in SystemShelf.allCases {
            #expect(try await shelf(system, in: library).id == system.id)
        }
    }

    @Test(arguments: Implementation.allCases)
    func savingMovesAndSetsDates(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        try await library.save(dune, to: shelf(.wantTo, in: library).id)
        let saved = try await library.save(dune, to: shelf(.inProgress, in: library).id)

        #expect(saved.log.startedAt == now)
        #expect(try await library.shelves().map(\.itemCount) == [0, 1, 0])
        #expect(try await library.items(on: shelf(.inProgress, in: library).id).map(\.id) == [dune.id])
    }

    @Test(arguments: Implementation.allCases)
    func updateLogTrimsAndRemoveDeletes(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        try await library.save(dune, to: shelf(.wantTo, in: library).id)

        try await library.updateLog(ReadingLog(rating: Rating(stars: 4), review: "  "), for: dune.id)
        #expect(try await library.item(for: dune.id)?.log == ReadingLog(rating: Rating(stars: 4)))

        try await library.remove(dune.id)
        #expect(try await library.item(for: dune.id) == nil)
        await #expect(throws: LibraryError.itemNotFound) {
            try await library.updateLog(ReadingLog(), for: dune.id)
        }
    }

    @Test(arguments: Implementation.allCases)
    func allItemsNewestFirstAcrossShelves(_ implementation: Implementation) async throws {
        var clock = now
        let library = try implementation.make(now: { clock })
        try await library.save(dune, to: shelf(.wantTo, in: library).id)
        clock += 60
        try await library.save(PreviewCatalog.film, to: shelf(.finished, in: library).id)

        #expect(try await library.allItems().map(\.id) == [PreviewCatalog.film.id, dune.id])
    }

    /// Restoring writes what it's given: no "started" date appears just
    /// because the item lands on In Progress.
    @Test(arguments: Implementation.allCases)
    func restoreKeepsDatesAndLogVerbatim(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        let addedAt = Date(timeIntervalSince1970: 1_600_000_000)
        let log = ReadingLog(rating: Rating(stars: 3), review: "Kept", progress: 10)
        // Padded: both stores trim reviews, on restore as on edit.
        var padded = log
        padded.review = "  Kept \n"
        let archived = LibraryItem(media: dune, shelfID: ShelfID(rawValue: UUID()), shelfName: "", log: padded, addedAt: addedAt)

        let inProgress = try await shelf(.inProgress, in: library)
        try await library.restore(archived, to: inProgress.id)

        let restored = try #require(try await library.item(for: dune.id))
        #expect(restored.log == log)
        #expect(restored.addedAt == addedAt)
        #expect(restored.shelfID == inProgress.id)
        #expect(restored.media == dune)
    }

    /// Re-saving from a screen with less data (no year, no cover) keeps
    /// what the library already had.
    @Test(arguments: Implementation.allCases)
    func resavingKeepsDetailsTheNewSnapshotLacks(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        let full = MediaItem(id: dune.id, kind: .book, title: "Dune", creators: dune.creators,
                             coverURL: URL(string: "https://covers.openlibrary.org/b/id/1-M.jpg"), year: 1965)
        try await library.save(full, to: shelf(.wantTo, in: library).id)
        let sparse = MediaItem(id: dune.id, kind: .book, title: "Dune", creators: [], coverURL: nil, year: nil)

        let saved = try await library.save(sparse, to: shelf(.inProgress, in: library).id)

        #expect(saved.media == full)
    }

    @Test(arguments: Implementation.allCases)
    func movingOffFinishedClearsTheFinishDate(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        try await library.save(dune, to: shelf(.finished, in: library).id)

        let moved = try await library.save(dune, to: shelf(.wantTo, in: library).id)

        #expect(moved.log.finishedAt == nil)
    }

    @Test(arguments: Implementation.allCases)
    func savingToAMissingShelfChangesNothing(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        await #expect(throws: LibraryError.shelfNotFound) {
            try await library.save(dune, to: ShelfID(rawValue: UUID()))
        }
        #expect(try await library.allItems().isEmpty)
    }

    @Test(arguments: Implementation.allCases)
    func shelfNameRules(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        _ = try await library.createShelf(named: "Book Club")

        await #expect(throws: LibraryError.duplicateShelfName) { try await library.createShelf(named: "book club") }
        await #expect(throws: LibraryError.duplicateShelfName) { try await library.createShelf(named: "Want to Watch") }
        await #expect(throws: LibraryError.emptyShelfName) { try await library.createShelf(named: " ") }
    }

    @Test(arguments: Implementation.allCases)
    func deletingCustomShelfKeepsItsItems(_ implementation: Implementation) async throws {
        let library = try implementation.make(now: now)
        let club = try await library.createShelf(named: "Book Club")
        try await library.save(dune, to: club.id)

        try await library.deleteShelf(club.id)

        #expect(try await library.item(for: dune.id)?.shelfID == shelf(.wantTo, in: library).id)
        await #expect(throws: LibraryError.cannotDeleteSystemShelf) {
            try await library.deleteShelf(shelf(.finished, in: library).id)
        }
    }
}
