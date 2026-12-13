import Core
import Data
import Foundation
import Observation

/// The Stats tab. Recomputes on every appearance: a local fetch plus some
/// counting is cheap, and the library may have changed in another tab.
@MainActor
@Observable
final class StatsViewModel {
    private(set) var state: Loadable<LibraryStats> = .idle

    private let library: any LibraryRepository
    private let now: () -> Date
    private let calendar: Calendar

    /// `now` and `calendar` are injectable so tests can pin "this month".
    init(library: any LibraryRepository, now: @escaping () -> Date = { .now }, calendar: Calendar = .current) {
        self.library = library
        self.now = now
        self.calendar = calendar
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            // One after the other, not `async let`: both run on the main
            // actor (the repository's), so there's nothing to overlap.
            let items = try await library.allItems()
            let inProgress = try await library.shelves().first { $0.system == .inProgress }?.id
            state = .loaded(StatsCalculator.stats(for: items, inProgressShelf: inProgress, now: now(), calendar: calendar))
        } catch {
            state = .failed(error)
        }
    }
}
