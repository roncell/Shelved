import Foundation
import Testing
@testable import Core
@testable import Data
@testable import Shelved
@testable import WidgetSupport

/// The app side of the widget: what goes into the snapshot, and when it's written.
@MainActor
struct WidgetSnapshotTests {
    private func temporaryStore() throws -> WidgetSnapshotStore {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return WidgetSnapshotStore(directory: directory)
    }

    @Test func storeRoundTrips() throws {
        let store = try temporaryStore()
        #expect(store.read() == nil)
        let snapshot = WidgetSnapshot(generatedAt: Date(timeIntervalSince1970: 1_700_000_000), items: [
            WidgetItem(id: "a", title: "Dune", creators: "", progress: nil, fraction: nil, symbol: "book", url: nil),
        ])
        try store.write(snapshot)
        #expect(store.read() == snapshot)
    }

    @Test func itemCarriesWordingProgressAndLink() throws {
        let library = InMemoryLibraryRepository.preview()
        let dune = try #require(try library.item(for: PreviewCatalog.items[0].id))

        let item = WidgetSnapshotBuilder.widgetItem(from: dune)

        #expect(item.title == "Dune")
        #expect(item.creators == "Frank Herbert")
        #expect(item.progress == "Page 212 of 617")
        #expect(item.fraction == 212.0 / 617.0)
        #expect(item.url == URL(string: "shelved://item/openlibrary:work:OL893414W"))
    }

    @Test func onlyInProgressItemsNewestStartedFirst() throws {
        let inProgress = ShelfID(rawValue: UUID())
        func item(_ id: String, started: TimeInterval?, shelf: ShelfID) -> LibraryItem {
            LibraryItem(
                media: MediaItem(id: .openLibraryWork(id), kind: .book, title: id, creators: [], coverURL: nil, year: nil),
                shelfID: shelf, shelfName: "",
                log: ReadingLog(startedAt: started.map(Date.init(timeIntervalSince1970:))),
                addedAt: Date(timeIntervalSince1970: 0)
            )
        }
        let snapshot = WidgetSnapshotBuilder.snapshot(from: [
            item("old", started: 100, shelf: inProgress),
            item("new", started: 200, shelf: inProgress),
            item("elsewhere", started: 300, shelf: ShelfID(rawValue: UUID())),
        ], inProgressShelf: inProgress, now: .now)

        #expect(snapshot.items.map(\.title) == ["new", "old"])
    }

    @Test func writesAndReloadsOnlyWhenTheWidgetWouldChange() async throws {
        let store = try temporaryStore()
        var reloads = 0
        let base = InMemoryLibraryRepository()
        let library = WidgetSyncingLibraryRepository(
            wrapping: base, store: store, reloadWidgets: { reloads += 1 }, coalescingDelay: .zero
        )
        let shelves = try base.shelves()
        let inProgress = try #require(shelves.first { $0.system == .inProgress })
        let wantTo = try #require(shelves.first { $0.system == .wantTo })

        try await library.save(PreviewCatalog.items[1], to: wantTo.id)   // not in progress: widget unchanged…
        await library.waitForPendingRefresh()
        #expect(store.read()?.items == [])                               // …but the first write still happens
        let afterFirst = reloads

        try await library.save(PreviewCatalog.items[0], to: inProgress.id)
        await library.waitForPendingRefresh()
        #expect(store.read()?.items.map(\.title) == ["Dune"])
        #expect(reloads == afterFirst + 1)

        try await library.save(PreviewCatalog.items[1], to: wantTo.id)   // re-save elsewhere: no change
        await library.waitForPendingRefresh()
        #expect(reloads == afterFirst + 1)

        try await library.remove(PreviewCatalog.items[0].id)
        await library.waitForPendingRefresh()
        #expect(store.read()?.items == [])
        #expect(reloads == afterFirst + 2)
    }

    /// An import restores items one by one. Refreshing after each would
    /// re-read the whole library every time; a burst ends in one refresh.
    @Test func aBurstOfWritesRefreshesOnce() async throws {
        let store = try temporaryStore()
        var reloads = 0
        let base = InMemoryLibraryRepository()
        let library = WidgetSyncingLibraryRepository(
            wrapping: base, store: store, reloadWidgets: { reloads += 1 }, coalescingDelay: .milliseconds(50)
        )
        let inProgress = try #require(try base.shelves().first { $0.system == .inProgress })

        for number in 1...20 {
            let item = MediaItem(id: .openLibraryWork("OL\(number)W"), kind: .book, title: "\(number)",
                                 creators: [], coverURL: nil, year: nil)
            let archived = LibraryItem(media: item, shelfID: inProgress.id, shelfName: "", log: ReadingLog(), addedAt: .now)
            try await library.restore(archived, to: inProgress.id)
        }
        await library.waitForPendingRefresh()

        #expect(reloads == 1)
        #expect(store.read()?.items.count == WidgetSnapshotBuilder.maxItems)
    }
}
