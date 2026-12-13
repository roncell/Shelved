import Data
import Foundation
import Networking
import Persistence
import WidgetKit
import WidgetSupport

extension Dependencies {
    /// Passed by the UI tests (`ShelvedUITests`) to swap in offline fakes.
    static let uiTestingArgument = "-ui-testing"

    /// Picks the container for this launch.
    static func forLaunch(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> Dependencies {
        #if DEBUG
        // UI tests ask for fakes. Unit tests run inside the app as their host,
        // so without this check every test run would open the real library
        // on disk and rewrite the widget's snapshot.
        if arguments.contains(uiTestingArgument) || environment[unitTestingEnvironmentKey] != nil {
            return uiTesting()
        }
        #endif
        return live()
    }

    /// Set by XCTest in the process that hosts unit tests.
    static let unitTestingEnvironmentKey = "XCTestConfigurationFilePath"

    /// The real thing: Open Library and TMDB over the network, the library on disk.
    /// Without a TMDB token, books still work and films/shows explain why they don't.
    static func live() -> Dependencies {
        let tmdb: any MediaCatalog = AppSecrets.tmdbReadAccessToken().map { TMDBCatalog(readAccessToken: $0) }
            ?? UnavailableCatalog(.notConfigured)
        let series = WikidataSeriesCatalog()
        return Dependencies(
            catalog: CombinedCatalog(openLibrary: OpenLibraryCatalog(), tmdb: tmdb),
            series: series,
            library: widgetSyncing(SwiftDataLibraryRepository.onDisk()),
            clearCaches: {
                // Covers (AsyncImage) and API responses go through URLSession.shared's
                // cache; series answers live in the catalog's own memory cache.
                URLCache.shared.removeAllCachedResponses()
                await series.clearCache()
            }
        )
    }

    /// Wraps the library so the home screen widget follows it. Without the
    /// App Group (e.g. a build with no entitlements) the library works as usual.
    private static func widgetSyncing(_ library: any LibraryRepository) -> any LibraryRepository {
        guard let store = WidgetSnapshotStore.appGroup() else { return library }
        let syncing = WidgetSyncingLibraryRepository(
            wrapping: library, store: store,
            reloadWidgets: { WidgetCenter.shared.reloadAllTimelines() }
        )
        Task { await syncing.refreshWidget() }
        return syncing
    }

    #if DEBUG
    /// Canned catalog and an empty in-memory library, so UI tests are
    /// offline, fast, and start from a clean slate every launch. Debug-only:
    /// the test hook doesn't ship in release builds.
    static func uiTesting() -> Dependencies {
        do {
            return Dependencies(
                catalog: PreviewCatalog(),
                series: PreviewSeriesCatalog(),
                library: try SwiftDataLibraryRepository.inMemory()
            )
        } catch {
            fatalError("Couldn't create the UI-testing library: \(error)")
        }
    }
    #endif
}
