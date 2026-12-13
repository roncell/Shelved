import Foundation
import Testing
@testable import Core
@testable import Data
@testable import SettingsFeature

@MainActor
struct SettingsViewModelTests {
    @Test func exportProducesADecodableFile() async throws {
        let viewModel = SettingsViewModel(library: InMemoryLibraryRepository.preview(), clearCaches: {})

        await viewModel.prepareExport()

        let document = try #require(viewModel.exportDocument)
        let archive = try LibraryArchiver.decode(document.data)
        #expect(archive.items.count == 4)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func importReportsWhatHappened() async throws {
        let data = try LibraryArchiver.encode(try await LibraryArchiver.archive(of: InMemoryLibraryRepository.preview()))
        let viewModel = SettingsViewModel(library: InMemoryLibraryRepository(), clearCaches: {})

        await viewModel.importData(data)

        #expect(viewModel.message == "Imported 4 items.")
        #expect(!viewModel.isWorking)
    }

    @Test func importSummaryMentionsKeptAndSkipped() {
        let text = SettingsViewModel.describe(.init(imported: 1, alreadySaved: 2, skipped: 1))
        #expect(text == "Imported 1 item. Already in your library, left as is: 2 items. Skipped (unreadable): 1 item.")
    }

    @Test func badFileShowsAnError() async {
        let viewModel = SettingsViewModel(library: InMemoryLibraryRepository(), clearCaches: {})
        await viewModel.importData(Data("nope".utf8))
        #expect(viewModel.errorMessage == LibraryArchiveError.unreadable.userMessage)
        #expect(viewModel.message == nil)
    }

    @Test func clearCacheRunsTheAppsClosure() async {
        var cleared = false
        let viewModel = SettingsViewModel(library: InMemoryLibraryRepository(), clearCaches: { cleared = true })
        await viewModel.clearCache()
        #expect(cleared)
        #expect(viewModel.message != nil)
    }

    /// 8 pm on 12 December in Toronto is already the 13th in UTC.
    @Test func exportFilenameUsesTheLocalDate() throws {
        let toronto = try #require(TimeZone(identifier: "America/Toronto"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = toronto
        let evening = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 20)))
        let viewModel = SettingsViewModel(library: InMemoryLibraryRepository(), clearCaches: {},
                                          now: { evening }, timeZone: toronto)

        #expect(viewModel.exportFilename == "Shelved Library 2026-12-12")
    }
}
