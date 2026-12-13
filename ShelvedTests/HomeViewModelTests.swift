import Foundation
import Testing
@testable import Core
@testable import Data
@testable import HomeFeature

@MainActor
struct HomeViewModelTests {
    @Test func emptyLibraryIsEmpty() async {
        let viewModel = HomeViewModel(library: InMemoryLibraryRepository())
        await viewModel.load()
        #expect(viewModel.state.value?.isEmpty == true)
    }

    @Test func splitsCurrentFromRecent() async throws {
        var clock = Date(timeIntervalSince1970: 1_700_000_000)
        let library = InMemoryLibraryRepository(now: { clock })
        let shelves = try library.shelves()
        let inProgress = try #require(shelves.first { $0.system == .inProgress })
        let wantTo = try #require(shelves.first { $0.system == .wantTo })
        try library.save(PreviewCatalog.items[0], to: inProgress.id)
        clock += 60
        try library.save(PreviewCatalog.items[1], to: wantTo.id)
        clock += 60
        try library.save(PreviewCatalog.film, to: inProgress.id)   // started last

        let viewModel = HomeViewModel(library: library, now: { clock })
        await viewModel.load()

        let dashboard = try #require(viewModel.state.value)
        #expect(dashboard.current.map(\.id) == [PreviewCatalog.film.id, PreviewCatalog.items[0].id])
        #expect(dashboard.recent.map(\.id) == [PreviewCatalog.items[1].id])   // not repeated from current
        #expect(dashboard.totalItems == 3)
    }

    @Test func recentIsCapped() async throws {
        let library = InMemoryLibraryRepository()
        let wantTo = try #require(try library.shelves().first { $0.system == .wantTo })
        for number in 1...8 {
            let item = MediaItem(id: .openLibraryWork("OL\(number)W"), kind: .book, title: "\(number)",
                                 creators: [], coverURL: nil, year: nil)
            try library.save(item, to: wantTo.id)
        }

        let viewModel = HomeViewModel(library: library)
        await viewModel.load()

        #expect(viewModel.state.value?.recent.count == HomeViewModel.recentLimit)
    }

    @Test func failureShowsError() async {
        let viewModel = HomeViewModel(library: FailingLibraryRepository())
        await viewModel.load()
        guard case .failed = viewModel.state else {
            Issue.record("Expected a failure, got \(viewModel.state)")
            return
        }
    }
}
