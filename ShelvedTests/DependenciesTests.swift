import Foundation
import Testing
@testable import Data
@testable import Shelved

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
}
