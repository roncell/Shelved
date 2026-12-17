import Core
import Data
import Foundation

/// Every Open Library endpoint the app uses, in one place.
/// Docs: https://openlibrary.org/developers/api
nonisolated enum OpenLibraryAPI {
    static let host = "openlibrary.org"

    /// Open Library asks apps to identify themselves. Add a contact email
    /// before shipping, e.g. "Shelved/0.1 (you@example.com)".
    static let userAgent = "Shelved/0.1 (iOS learning project)"

    /// Ask only for the fields we map. Smaller responses, faster decoding.
    private static let searchFields = "key,title,author_name,author_key,cover_i,first_publish_year"

    /// GET /search.json?q=du*&page=1&limit=20
    static func search(query: String, page: Int, limit: Int) -> Endpoint<OLSearchResponse> {
        Endpoint(host: host, path: "/search.json", queryItems: [
            URLQueryItem(name: "q", value: prefixQuery(query)),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "fields", value: searchFields),
        ])
    }

    /// See `prefixQuery`.
    static let minimumPrefixLength = 4

    /// Also matches the last word as a prefix, so results appear while typing:
    ///   "prid"        → "(prid OR prid*)"    (finds Pride and Prejudice mid-word)
    ///   "frank herb"  → "frank (herb OR herb*)"
    ///
    /// Open Library matches whole words, so "dun" alone would only find the
    /// word "dun". But a wildcard on its own switches off relevance ranking:
    /// every match scores the same and the most popular books win, which put
    /// Jane Eyre above Dune for "dune*". Keeping the exact word next to the
    /// wildcard restores ranking for finished words.
    ///
    /// Left unchanged when the last word is shorter than four characters, or
    /// ends in punctuation like `"` or `*` (the user is writing their own
    /// query syntax). Short wildcards match too many words: "pri*" makes Open
    /// Library give up after 11 s with a 503, where "prid*" answers in ~3 s.
    /// Shorter words are still searched as whole words, so "It" finds It.
    static func prefixQuery(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastWord = trimmed.split(separator: " ").last,
              lastWord.count >= minimumPrefixLength,
              lastWord.last?.isLetter == true || lastWord.last?.isNumber == true
        else { return trimmed }
        let rest = trimmed.dropLast(lastWord.count)
        return "\(rest)(\(lastWord) OR \(lastWord)*)"
    }

    /// GET /search.json?q=author_key:OL79034A&page=1&limit=20
    ///
    /// Uses search rather than /authors/{id}/works.json: search ranks by
    /// popularity (Dune first, not whatever was edited last) and returns
    /// covers and years in the same shape the search screen already maps.
    /// The query is exact, so no `prefixQuery`.
    static func works(byAuthor authorID: String, page: Int, limit: Int) -> Endpoint<OLSearchResponse> {
        Endpoint(host: host, path: "/search.json", queryItems: [
            URLQueryItem(name: "q", value: "author_key:\(authorID)"),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "fields", value: searchFields),
        ])
    }

    /// GET /search.json?q=key:(/works/OL1W OR /works/OL2W)
    ///
    /// Many works in one request, with covers and years. Merged (redirected)
    /// IDs aren't in the search index, so callers fall back to `work(id:)`.
    static func works(ids: [String]) -> Endpoint<OLSearchResponse> {
        let keys = ids.map { "/works/\($0)" }.joined(separator: " OR ")
        return Endpoint(host: host, path: "/search.json", queryItems: [
            URLQueryItem(name: "q", value: "key:(\(keys))"),
            URLQueryItem(name: "limit", value: String(ids.count)),
            URLQueryItem(name: "fields", value: searchFields),
        ])
    }

    /// GET /works/OL893414W.json
    static func work(id: String) -> Endpoint<OLWork> {
        Endpoint(host: host, path: "/works/\(id).json")
    }

    /// GET /authors/OL79034A.json
    static func author(id: String) -> Endpoint<OLAuthor> {
        Endpoint(host: host, path: "/authors/\(id).json")
    }
}
