import Foundation
import Testing
@testable import Core
@testable import Navigation

struct DeepLinkTests {
    private func link(_ string: String) -> DeepLink? {
        URL(string: string).flatMap(DeepLink.init(url:))
    }

    @Test(arguments: AppTab.allCases)
    func tabNameOpensThatTab(_ tab: AppTab) {
        #expect(link("shelved://\(tab.rawValue)") == DeepLink(tab: tab))
    }

    @Test func itemOpensOnHome() {
        #expect(link("shelved://item/openlibrary:work:OL893414W")
            == DeepLink(tab: .home, routes: [.itemDetail(.openLibraryWork("OL893414W"))]))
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
        #expect(link("shelved://shelf/\(id.uuidString)") == DeepLink(tab: .library, routes: [.shelf(ShelfID(rawValue: id))]))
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
    ])
    func rejectsMalformed(_ string: String) {
        #expect(link(string) == nil)
    }

    @Test func rejectsVeryDeepLinks() {
        let pairs = Array(repeating: "item/openlibrary:work:OL1W", count: DeepLink.maxRoutes + 1).joined(separator: "/")
        #expect(link("shelved://\(pairs)") == nil)
    }

    @Test(arguments: [
        DeepLink(tab: .stats),
        DeepLink(tab: .home, routes: [.itemDetail(.openLibraryWork("OL893414W")), .creator(.openLibraryAuthor("OL79034A"))]),
        DeepLink(tab: .home, routes: [.review(.tmdbShow(95396))]),
    ])
    func urlRoundTrips(_ original: DeepLink) throws {
        let url = try #require(original.url)
        #expect(DeepLink(url: url) == original)
    }
}
