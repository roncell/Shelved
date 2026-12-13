import Core
import Data
import Foundation
import Observation

/// The Home tab: what you're in the middle of, what you added lately, and
/// a couple of numbers. Reloads on every appearance, like Library.
@MainActor
@Observable
final class HomeViewModel {
    struct Dashboard: Equatable {
        /// Items on the In Progress shelf, most recently started first.
        let current: [LibraryItem]
        /// The newest additions that aren't already listed under `current`.
        let recent: [LibraryItem]
        let finishedThisYear: Int
        let totalItems: Int

        var isEmpty: Bool { totalItems == 0 }
    }

    static let recentLimit = 5

    private(set) var state: Loadable<Dashboard> = .idle

    private let library: any LibraryRepository
    private let now: () -> Date
    private let calendar: Calendar

    init(library: any LibraryRepository, now: @escaping () -> Date = { .now }, calendar: Calendar = .current) {
        self.library = library
        self.now = now
        self.calendar = calendar
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            let items = try await library.allItems()
            let inProgress = try await library.shelves().first { $0.system == .inProgress }?.id
            let current = items
                .filter { $0.shelfID == inProgress }
                .sorted { ($0.log.startedAt ?? $0.addedAt) > ($1.log.startedAt ?? $1.addedAt) }
            let currentIDs = Set(current.map(\.id))
            state = .loaded(Dashboard(
                current: current,
                recent: Array(items.filter { !currentIDs.contains($0.id) }.prefix(Self.recentLimit)),
                finishedThisYear: items.finishedCount(inYearOf: now(), calendar: calendar),
                totalItems: items.count
            ))
        } catch {
            state = .failed(error)
        }
    }
}
