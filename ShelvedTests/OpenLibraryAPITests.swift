import Foundation
import Testing
@testable import Core
@testable import Data
@testable import Networking

struct OpenLibraryAPITests {
    @Test(arguments: [
        ("prid", "(prid OR prid*)"),
        ("dune", "(dune OR dune*)"),   // exact word kept, so Dune ranks first
        ("frank herb", "frank (herb OR herb*)"),
        ("  prid  ", "(prid OR prid*)"),  // trims first
        ("pri", "pri"),                // three letters: too broad, Open Library times out
        ("frank her", "frank her"),
        ("frank h", "frank h"),
        ("\"dune\"", "\"dune\""),   // user's own exact-phrase syntax
        ("dun*", "dun*"),           // already a wildcard
        ("", ""),
    ] as [(String, String)])
    func prefixQuery(input: String, expected: String) {
        #expect(OpenLibraryAPI.prefixQuery(input) == expected)
    }

    @Test func searchEndpointSendsPrefixQuery() throws {
        let url = try OpenLibraryAPI.search(query: "dune", page: 2, limit: 20).makeURL()
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        #expect(items.first { $0.name == "q" }?.value == "(dune OR dune*)")
        #expect(items.first { $0.name == "page" }?.value == "2")
    }

    @Test func worksEndpointQueriesAuthorKeyExactly() throws {
        let url = try OpenLibraryAPI.works(byAuthor: "OL79034A", page: 3, limit: 20).makeURL()
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        // No trailing "*": this is an exact key lookup, not a typed prefix.
        #expect(items.first { $0.name == "q" }?.value == "author_key:OL79034A")
        #expect(items.first { $0.name == "page" }?.value == "3")
    }
}
