import Core
import Foundation

/// A `shelved://` URL, parsed into a tab and the screens to push on it.
///
/// Format: a tab name on its own, or `kind/key` pairs that become routes
/// in order. Keys are the same storage keys the library uses:
///
///     shelved://library
///     shelved://item/openlibrary:work:OL893414W
///     shelved://item/tmdb:film:329865/creator/tmdb:person:137427
///     shelved://series/wikidata:Q45875
///     shelved://shelf/6F9619FF-8B86-D011-B42D-00C04FC964FF
///
/// Links to items, people and series open on Home: the app's front door,
/// and a tab whose stack the user isn't in the middle of. Shelf links open
/// on Library, where shelves live.
///
/// A plain value with no SwiftUI, so parsing is unit tested on its own.
public nonisolated struct DeepLink: Hashable, Sendable {
    public static let scheme = "shelved"
    /// A link deeper than this is junk, not navigation.
    static let maxRoutes = 10

    public let tab: AppTab
    public let routes: [Route]

    /// A tab on its own: `shelved://library`.
    public init(tab: AppTab) {
        self.init(tab: tab, routes: [])
    }

    /// Screens to push. The tab follows from the first route, by the same
    /// rule the parser uses, so `url` always opens where this link does.
    public init(routes: [Route]) {
        if case .shelf = routes.first {
            self.init(tab: .library, routes: routes)
        } else {
            self.init(tab: .home, routes: routes)
        }
    }

    private init(tab: AppTab, routes: [Route]) {
        self.tab = tab
        self.routes = routes
    }

    public init?(url: URL) {
        // Decoded, like `pathComponents`: `it%65m` is "item" either way.
        guard url.scheme?.lowercased() == Self.scheme, let host = url.host(percentEncoded: false), !host.isEmpty else { return nil }
        let path = url.pathComponents.filter { $0 != "/" }

        // shelved://library — a tab, nothing pushed.
        if path.isEmpty {
            guard let tab = AppTab(rawValue: host.lowercased()) else { return nil }
            self.init(tab: tab)
            return
        }

        // shelved://kind/key/kind/key…
        let tokens = [host] + path
        guard tokens.count.isMultiple(of: 2), tokens.count / 2 <= Self.maxRoutes else { return nil }
        var routes: [Route] = []
        for index in stride(from: 0, to: tokens.count, by: 2) {
            guard let route = Self.route(kind: tokens[index].lowercased(), key: tokens[index + 1]) else { return nil }
            routes.append(route)
        }
        self.init(routes: routes)
    }

    /// The link back as a URL, e.g. for a widget to open. nil for a stack
    /// deeper than links allow.
    public var url: URL? {
        guard routes.count <= Self.maxRoutes else { return nil }
        var components = URLComponents()
        components.scheme = Self.scheme
        let pairs = routes.map(Self.pair(for:))
        guard let first = pairs.first else {
            components.host = tab.rawValue
            return components.url
        }
        // The first kind is the host; everything after it is the path.
        components.host = first.kind
        let rest = [first.key] + pairs.dropFirst().flatMap { [$0.kind, $0.key] }
        components.path = "/" + rest.joined(separator: "/")
        return components.url
    }

    private static func route(kind: String, key: String) -> Route? {
        switch kind {
        case "item": MediaID(storageKey: key).map(Route.itemDetail)
        case "creator": CreatorID(storageKey: key).map(Route.creator)
        case "series": SeriesID(storageKey: key).map(Route.series)
        case "shelf": UUID(uuidString: key).map { .shelf(ShelfID(rawValue: $0)) }
        case "review": MediaID(storageKey: key).map(Route.review)
        default: nil
        }
    }

    private static func pair(for route: Route) -> (kind: String, key: String) {
        switch route {
        case .itemDetail(let id): ("item", id.storageKey)
        case .creator(let id): ("creator", id.storageKey)
        case .series(let id): ("series", id.storageKey)
        case .shelf(let id): ("shelf", id.rawValue.uuidString)
        case .review(let id): ("review", id.storageKey)
        }
    }
}
