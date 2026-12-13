import Core
import Data
import Foundation
import Observation

@MainActor
@Observable
final class ItemDetailViewModel {
    let id: MediaID
    private(set) var state: Loadable<MediaDetail> = .idle
    /// Set if this item is in the user's library.
    private(set) var libraryItem: LibraryItem?
    /// Every shelf, for the Add to Shelf menu.
    private(set) var shelves: [ShelfSummary] = []
    /// True when the network failed and we're showing the saved snapshot.
    private(set) var isShowingSavedCopy = false
    /// "Book 1 of 6 · Dune". nil when not in a series, or the lookup failed.
    private(set) var seriesMembership: SeriesMembership?
    var actionError: String?
    /// Whether the series lookup finished (with or without a series).
    private var hasLookedUpSeries = false

    private let catalog: any MediaCatalog
    private let series: any SeriesCatalog
    private let library: any LibraryRepository

    init(id: MediaID, catalog: any MediaCatalog, series: any SeriesCatalog, library: any LibraryRepository) {
        self.id = id
        self.catalog = catalog
        self.series = series
        self.library = library
    }

    /// `.task` runs every time the screen appears, including when you come
    /// *back* from the creator or review screen. The remote detail is kept;
    /// the library part is re-read, since the review screen may have changed it.
    func loadIfNeeded() async {
        guard case .loaded = state else {
            await load()
            return
        }
        if isShowingSavedCopy {
            // Offline copy on screen: try the network quietly, keeping the
            // copy visible instead of flashing a spinner on every return.
            if let fresh = try? await catalog.detail(for: id), !Task.isCancelled {
                state = .loaded(fresh)
                isShowingSavedCopy = false
            }
        }
        await refreshLibrary()
        // A lookup cut short last time (the user tapped away mid-request) gets another go.
        if !hasLookedUpSeries { await loadSeries() }
    }

    func load() async {
        state = .loading
        isShowingSavedCopy = false
        do {
            state = .loaded(try await catalog.detail(for: id))
        } catch {
            // Closed mid-load: go back to idle so the next appearance starts fresh.
            if Task.isCancelled {
                state = .idle
                return
            }
            // Offline (or Open Library is down) but the book is saved: show
            // what we have instead of an error. Local data backs up remote.
            if let saved = try? await library.item(for: id) {
                state = .loaded(MediaDetail(saved: saved.media))
                isShowingSavedCopy = true
            } else {
                state = .failed(error)
            }
        }
        await refreshLibrary()
        await loadSeries()
    }

    /// A second source, looked up after the detail because matching uses
    /// the loaded title and authors. Failure hides the row, nothing more.
    private func loadSeries() async {
        guard let detail = state.value, detail.kind == .book else { return }
        do {
            seriesMembership = try await series.membership(of: detail.item)
            hasLookedUpSeries = true
        } catch {
            // Cancelled: try again next appearance. Failed: no row this time,
            // but a later appearance may succeed, so leave the flag unset too.
        }
    }

    func addToShelf(_ shelfID: ShelfID) async {
        guard let detail = state.value else { return }
        do {
            libraryItem = try await library.save(detail.item, to: shelfID)
            await rememberRedirect()
            shelves = try await library.shelves()
        } catch {
            actionError = error.userMessage
        }
    }

    func removeFromLibrary() async {
        guard let libraryItem else { return }
        do {
            try await library.remove(libraryItem.id)
            self.libraryItem = nil
            shelves = try await library.shelves()
        } catch {
            actionError = error.userMessage
        }
    }

    /// Opened by an old ID that the catalog redirected: tell the library, so
    /// the next visit through the same link finds the saved copy offline,
    /// when there's no catalog to follow the redirect.
    private func rememberRedirect() async {
        guard !isShowingSavedCopy, let currentID = state.value?.id, currentID != id, libraryItem != nil else { return }
        // Best effort: without it, only offline visits by the old ID miss.
        try? await library.recordAlias(id, for: currentID)
    }

    private func refreshLibrary() async {
        // Look up by the loaded detail's ID: the catalog may have followed a
        // redirect, and saved items always use the canonical ID.
        let currentID = state.value?.id ?? id
        // Read separately, so one failing doesn't leave the other stale.
        do {
            libraryItem = try await library.item(for: currentID)
            await rememberRedirect()
        } catch {
            libraryItem = nil
            actionError = error.userMessage
        }
        do {
            shelves = try await library.shelves()
        } catch {
            actionError = error.userMessage
        }
    }
}
