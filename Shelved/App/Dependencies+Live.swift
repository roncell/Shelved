import Data
import Foundation
import Networking
import os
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
        let (library, isTemporary) = openLibrary { try SwiftDataLibraryRepository.onDisk() }
        return Dependencies(
            catalog: CombinedCatalog(openLibrary: OpenLibraryCatalog(), tmdb: tmdb),
            series: series,
            // A temporary library must not reach the widget: its empty
            // snapshot would replace the last good one.
            library: isTemporary ? library : widgetSyncing(library),
            clearCaches: {
                // Covers (AsyncImage) and API responses go through URLSession.shared's
                // cache; series answers live in the catalog's own memory cache.
                URLCache.shared.removeAllCachedResponses()
                await series.clearCache()
            },
            libraryIsTemporary: isTemporary
        )
    }

    /// Opens the saved library, or falls back to an empty in-memory one.
    ///
    /// The fallback keeps the app usable (search, browsing) and leaves the
    /// file on disk untouched, so a later version with a fixed migration can
    /// still open it. It used to be silent; now the flag lets the UI say that
    /// nothing saved this launch will be kept.
    static func openLibrary(
        _ open: () throws -> any LibraryRepository
    ) -> (library: any LibraryRepository, isTemporary: Bool) {
        do {
            return (try open(), false)
        } catch {
            logger.error("Couldn't open the library store: \(String(describing: error), privacy: .public)")
            do {
                return (try SwiftDataLibraryRepository.inMemory(), true)
            } catch {
                fatalError("Couldn't create even an in-memory library: \(error)")
            }
        }
    }

    private static let logger = Logger(subsystem: "com.rohansubramaniam.Shelved", category: "Dependencies")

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
