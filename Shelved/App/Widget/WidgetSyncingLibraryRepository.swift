import Core
import Data
import Foundation
import WidgetSupport

/// A `LibraryRepository` that passes every call through to another one, and
/// after each change refreshes the widget's snapshot.
///
/// The decorator pattern: same protocol in and out, one extra behavior
/// around it. Screens never know it's there, the SwiftData repository
/// stays free of widget code, and tests can wrap the in-memory fake.
///
/// `reloadWidgets` is passed in rather than calling WidgetKit here: it keeps
/// this file free of SwiftUI (whose own `LibraryItem` would clash with
/// ours) and lets tests count reloads.
@MainActor
final class WidgetSyncingLibraryRepository: LibraryRepository {
    private let base: any LibraryRepository
    private let store: WidgetSnapshotStore
    private let reloadWidgets: @MainActor () -> Void
    private let now: () -> Date
    private let coalescingDelay: Duration
    private var pendingRefresh: Task<Void, Never>?

    /// - Parameter coalescingDelay: how long to wait for more writes before
    ///   refreshing. An import restores items one by one; refreshing after
    ///   each would re-read the whole library every time (quadratic). Tests pass `.zero`.
    init(
        wrapping base: any LibraryRepository,
        store: WidgetSnapshotStore,
        reloadWidgets: @escaping @MainActor () -> Void,
        now: @escaping () -> Date = { .now },
        coalescingDelay: Duration = .milliseconds(300)
    ) {
        self.base = base
        self.store = store
        self.reloadWidgets = reloadWidgets
        self.now = now
        self.coalescingDelay = coalescingDelay
    }

    // MARK: Reads pass straight through

    func shelves() async throws -> [ShelfSummary] { try await base.shelves() }
    func items(on shelf: ShelfID) async throws -> [LibraryItem] { try await base.items(on: shelf) }
    func item(for id: MediaID) async throws -> LibraryItem? { try await base.item(for: id) }
    func allItems() async throws -> [LibraryItem] { try await base.allItems() }
    /// A lookup aid, invisible in the widget: no refresh.
    func recordAlias(_ alias: MediaID, for id: MediaID) async throws { try await base.recordAlias(alias, for: id) }

    // MARK: Writes refresh the widget afterwards

    @discardableResult
    func save(_ media: MediaItem, to shelf: ShelfID) async throws -> LibraryItem {
        let item = try await base.save(media, to: shelf)
        scheduleRefresh()
        return item
    }

    func remove(_ id: MediaID) async throws {
        try await base.remove(id)
        scheduleRefresh()
    }

    func updateLog(_ log: ReadingLog, for id: MediaID) async throws {
        try await base.updateLog(log, for: id)
        scheduleRefresh()
    }

    func restore(_ item: LibraryItem, to shelf: ShelfID) async throws {
        try await base.restore(item, to: shelf)
        scheduleRefresh()
    }

    func createShelf(named name: String) async throws -> ShelfSummary {
        // A new shelf is empty: nothing for the widget to show.
        try await base.createShelf(named: name)
    }

    func deleteShelf(_ id: ShelfID) async throws {
        try await base.deleteShelf(id)
        scheduleRefresh()
    }

    /// Restarts a short timer on every write, so a burst of writes (an
    /// import, "Add all") ends in one refresh.
    private func scheduleRefresh() {
        pendingRefresh?.cancel()
        let delay = coalescingDelay
        pendingRefresh = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.refreshWidget()
        }
    }

    /// Waits for a scheduled refresh to finish. For tests.
    func waitForPendingRefresh() async {
        await pendingRefresh?.value
    }

    /// Also called at launch, so a fresh install (or an app update that
    /// changed the wording) gets a current snapshot before any edit.
    ///
    /// Failures are swallowed: a stale widget is better than an error on
    /// the screen where the user just saved a book successfully.
    func refreshWidget() async {
        guard let items = try? await base.allItems(),
              let shelves = try? await base.shelves() else { return }
        let inProgress = shelves.first { $0.system == .inProgress }?.id
        let snapshot = WidgetSnapshotBuilder.snapshot(from: items, inProgressShelf: inProgress, now: now())
        guard store.read()?.items != snapshot.items else { return }   // nothing the widget would show changed
        do {
            try store.write(snapshot)
            reloadWidgets()
        } catch {
            assertionFailure("Couldn't write the widget snapshot: \(error)")
        }
    }
}
