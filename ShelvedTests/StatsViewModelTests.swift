import Foundation
import Testing
@testable import Core
@testable import Data
@testable import StatsFeature

@MainActor
struct StatsViewModelTests {
    @Test func countsTheInProgressShelf() async throws {
        let library = InMemoryLibraryRepository.preview()   // Dune is In Progress
        let viewModel = StatsViewModel(library: library)

        await viewModel.load()

        let stats = try #require(viewModel.state.value)
        let total = try library.allItems().count
        #expect(stats.inProgress == 1)
        #expect(stats.totalItems == total)
    }

    @Test func failureShowsError() async {
        let viewModel = StatsViewModel(library: FailingLibraryRepository())
        await viewModel.load()
        guard case .failed = viewModel.state else {
            Issue.record("Expected .failed, got \(viewModel.state)")
            return
        }
    }
}
