import Foundation
import Testing
@testable import Core
@testable import Data

@MainActor
struct LibraryArchiverTests {
    private let addedAt = Date(timeIntervalSince1970: 1_600_000_000)

    /// A library with one rated book on a custom shelf and one film on Finished.
    private func populatedLibrary() async throws -> InMemoryLibraryRepository {
        var clock = addedAt
        let library = InMemoryLibraryRepository(now: { clock })
        let club = try library.createShelf(named: "Book Club")
        _ = try library.createShelf(named: "Empty Shelf")
        try library.save(PreviewCatalog.items[0], to: club.id)
        try library.updateLog(ReadingLog(rating: Rating(stars: 4.5), review: "Spice", progress: 10, progressTotal: 600),
                              for: PreviewCatalog.items[0].id)
        clock += 60
        let finished = try #require(try library.shelves().first { $0.system == .finished })
        try library.save(PreviewCatalog.film, to: finished.id)
        return library
    }

    @Test func roundTripIntoAnEmptyLibrary() async throws {
        let source = try await populatedLibrary()
        let data = try LibraryArchiver.encode(try await LibraryArchiver.archive(of: source))
        let target = InMemoryLibraryRepository()

        let summary = try await LibraryArchiver.restore(try LibraryArchiver.decode(data), into: target)

        #expect(summary == .init(imported: 2, alreadySaved: 0, skipped: 0))
        // Same items, logs and dates; shelves matched by name, not ID.
        let original = try source.allItems()
        let restored = try target.allItems()
        #expect(restored.map(\.media) == original.map(\.media))
        #expect(restored.map(\.log) == original.map(\.log))
        #expect(restored.map(\.addedAt) == original.map(\.addedAt))
        #expect(restored.map(\.shelfName) == ["Finished", "Book Club"])
        // Empty custom shelves come back too.
        #expect(try target.shelves().contains { $0.name == "Empty Shelf" })
    }

    @Test func importNeverOverwritesWhatsAlreadySaved() async throws {
        let archive = try await LibraryArchiver.archive(of: try await populatedLibrary())
        let target = InMemoryLibraryRepository()
        let wantTo = try #require(try target.shelves().first { $0.system == .wantTo })
        try target.save(PreviewCatalog.items[0], to: wantTo.id)

        let summary = try await LibraryArchiver.restore(archive, into: target)

        #expect(summary == .init(imported: 1, alreadySaved: 1, skipped: 0))
        let kept = try #require(try target.item(for: PreviewCatalog.items[0].id))
        #expect(kept.shelfID == wantTo.id)
        #expect(kept.log == ReadingLog())
    }

    @Test func importingTwiceAddsNothing() async throws {
        let archive = try await LibraryArchiver.archive(of: try await populatedLibrary())
        let target = InMemoryLibraryRepository()
        _ = try await LibraryArchiver.restore(archive, into: target)

        let second = try await LibraryArchiver.restore(archive, into: target)

        #expect(second == .init(imported: 0, alreadySaved: 2, skipped: 0))
        #expect(try target.shelves().filter { $0.name == "Book Club" }.count == 1)
    }

    @Test func unknownIDsAndShelvesDegradeGracefully() async throws {
        var archive = try await LibraryArchiver.archive(of: try await populatedLibrary())
        archive.items[0].key = "goodreads:book:123"              // a source this version doesn't know
        archive.items[1].shelf = .init(system: "abandoned", name: "")  // a removed built-in shelf
        let target = InMemoryLibraryRepository()

        let summary = try await LibraryArchiver.restore(archive, into: target)

        #expect(summary.skipped == 1)
        let wantTo = try #require(try target.shelves().first { $0.system == .wantTo })
        #expect(try target.items(on: wantTo.id).count == 1)
    }

    @Test func newerVersionIsRejectedWithAClearError() throws {
        let data = Data(#"{"version": 99, "somethingNew": true}"#.utf8)
        #expect(throws: LibraryArchiveError.unsupportedVersion(99)) { try LibraryArchiver.decode(data) }
    }

    @Test(arguments: ["not json", #"{"hello": "world"}"#, #"{"version": 1}"#])
    func garbageIsUnreadable(_ text: String) {
        #expect(throws: LibraryArchiveError.unreadable) { try LibraryArchiver.decode(Data(text.utf8)) }
    }

    /// The file format is a contract with future versions: pin its keys.
    @Test func encodedKeysAreStable() async throws {
        let data = try LibraryArchiver.encode(try await LibraryArchiver.archive(of: try await populatedLibrary()))
        let json = try #require(String(data: data, encoding: .utf8))
        for key in ["\"version\" : 1", "\"exportedAt\"", "\"shelves\"", "\"items\"", "\"key\" : \"openlibrary:work:OL893414W\"",
                    "\"rating\" : 9", "\"addedAt\" : \"2020-09-13T12:26:40Z\""] {
            #expect(json.contains(key), "Missing \(key)")
        }
    }

    /// A custom shelf named like a built-in one (e.g. an export from a
    /// device in another language) lands on that built-in shelf.
    @Test func customShelfNamedLikeABuiltInOneMapsToIt() async throws {
        var archive = try await LibraryArchiver.archive(of: try await populatedLibrary())
        let index = try #require(archive.items.firstIndex { $0.shelf.system == nil })
        archive.items[index].shelf = .init(system: nil, name: "Finished")
        let target = InMemoryLibraryRepository()

        _ = try await LibraryArchiver.restore(archive, into: target)

        let finished = try #require(try target.shelves().first { $0.system == .finished })
        #expect(try target.items(on: finished.id).contains { $0.id.storageKey == archive.items[index].key })
    }
}
