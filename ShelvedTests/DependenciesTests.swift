import Foundation
import Testing
import Core
@testable import Data
@testable import Shelved

private struct StoreWontOpen: Error {}

/// The composition root's choice of container.
@MainActor
struct DependenciesTests {
    /// Unit tests run inside the app; the app must not open the real
    /// library or rewrite the widget snapshot while they do.
    @Test func unitTestHostGetsFakes() {
        let dependencies = Dependencies.forLaunch(
            arguments: [], environment: [Dependencies.unitTestingEnvironmentKey: "/tmp/x.xctestconfiguration"]
        )
        #expect(dependencies.catalog is PreviewCatalog)
        #expect(!(dependencies.library is WidgetSyncingLibraryRepository))
    }

    @Test func uiTestArgumentGetsFakes() {
        let dependencies = Dependencies.forLaunch(arguments: [Dependencies.uiTestingArgument], environment: [:])
        #expect(dependencies.catalog is PreviewCatalog)
    }

    /// A store that won't open used to be swapped for an empty one silently.
    /// Now the container says so, and the stand-in still works.
    @Test func unopenableStoreGivesWorkingTemporaryLibrary() async throws {
        let (library, isTemporary) = Dependencies.openLibrary { throw StoreWontOpen() }

        #expect(isTemporary)
        #expect(try await library.shelves().count == SystemShelf.allCases.count)
    }

    @Test func openedStoreIsNotTemporary() {
        let fake = InMemoryLibraryRepository()
        let (library, isTemporary) = Dependencies.openLibrary { fake }

        #expect(!isTemporary)
        #expect(library as AnyObject === fake as AnyObject)
    }
}
