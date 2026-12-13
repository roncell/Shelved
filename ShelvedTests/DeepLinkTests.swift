import Foundation
import Testing
@testable import Core
@testable import Navigation

struct DeepLinkTests {
    private func link(_ string: String) -> DeepLink? {
        URL(string: string).flatMap(DeepLink.init(url:))
    }

    private let dune = Route.itemDetail(.openLibraryWork("OL893414W"))

    @Test(arguments: AppTab.allCases)
    func tabNameOpensThatTab(_ tab: AppTab) {
        #expect(link("shelved://\(tab.rawValue)") == DeepLink(tab: tab))
    }

    @Test func itemOpensOnHome() {
        let parsed = link("shelved://item/openlibrary:work:OL893414W")
        #expect(parsed == DeepLink(routes: [dune]))
        #expect(parsed?.tab == .home)
    }

    @Test func pairsChainIntoAStack() {
        #expect(link("shelved://item/tmdb:film:329865/creator/tmdb:person:137427/series/wikidata:Q45875")?.routes == [
            .itemDetail(.tmdbFilm(329865)),
            .creator(.tmdbPerson(137427)),
            .series(.wikidata("Q45875")),
        ])
    }

    @Test func shelfOpensOnLibrary() throws {
        let id = try #require(UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF"))
        let parsed = link("shelved://shelf/\(id.uuidString)")
        #expect(parsed == DeepLink(routes: [.shelf(ShelfID(rawValue: id))]))
        #expect(parsed?.tab == .library)
    }

    /// Forms a link can arrive in from Safari, Messages or a QR code.
    @Test(arguments: [
        "SHELVED://Item/openlibrary:work:OL893414W",              // case in scheme and kind
        "shelved://item/openlibrary%3Awork%3AOL893414W",          // encoded key
        "shelved://it%65m/openlibrary:work:OL893414W",            // encoded host
        "shelved://item/openlibrary:work:OL893414W/",             // trailing slash
        "shelved://item/openlibrary:work:OL893414W?ref=share#top", // query and fragment ignored
    ])
    func acceptsEquivalentForms(_ string: String) {
        #expect(link(string)?.routes == [dune])
    }

    @Test func reviewLinkPushesTheEditor() {
        #expect(link("shelved://review/tmdb:show:95396")?.routes == [.review(.tmdbShow(95396))])
    }

    /// Anything not fully understood is rejected, never half-applied.
    @Test(arguments: [
        "https://item/openlibrary:work:OL1W",              // wrong scheme
        "shelved://",                                       // nothing
        "shelved://nowhere",                                // unknown tab
        "shelved://item",                                   // kind without a key
        "shelved://item/openlibrary:work:OL1W/creator",     // dangling kind
        "shelved://item/tmdb:film:abc",                     // bad key
        "shelved://movie/tmdb:film:1",                      // unknown kind
        "shelved://shelf/not-a-uuid",
        "shelved://series/wikidata:not-a-qid",              // rejected at parse time, not at the network
    ])
    func rejectsMalformed(_ string: String) {
        #expect(link(string) == nil)
    }

    @Test func maxRoutesIsTheLimit() {
        func pairs(_ count: Int) -> String {
            Array(repeating: "item/openlibrary:work:OL1W", count: count).joined(separator: "/")
        }
        #expect(link("shelved://\(pairs(DeepLink.maxRoutes))")?.routes.count == DeepLink.maxRoutes)
        #expect(link("shelved://\(pairs(DeepLink.maxRoutes + 1))") == nil)
    }

    @Test(arguments: [
        DeepLink(tab: .stats),
        DeepLink(routes: [.itemDetail(.openLibraryWork("OL893414W")), .creator(.openLibraryAuthor("OL79034A"))]),
        DeepLink(routes: [.review(.tmdbShow(95396))]),
        DeepLink(routes: [.series(.wikidata("Q45875"))]),
        DeepLink(routes: [.shelf(ShelfID(rawValue: UUID()))]),
    ])
    func urlRoundTrips(_ original: DeepLink) throws {
        let url = try #require(original.url)
        #expect(DeepLink(url: url) == original)
    }

    @Test func tooDeepAStackHasNoURL() {
        let routes = Array(repeating: dune, count: DeepLink.maxRoutes + 1)
        #expect(DeepLink(routes: routes).url == nil)
    }
}
