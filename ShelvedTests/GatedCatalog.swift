import Foundation
@testable import Core
@testable import Data

/// A catalog whose chosen search pages wait until the test releases them,
/// so a test can make things happen *while* a request is in flight.
actor GatedCatalog: MediaCatalog {
    private let stub: StubCatalog
    private let gatedPages: Set<Int>
    private var waiting: [Int: CheckedContinuation<Void, Never>] = [:]

    init(_ stub: StubCatalog, gatedPages: Set<Int>) {
        self.stub = stub
        self.gatedPages = gatedPages
    }

    func isWaiting(page: Int) -> Bool { waiting[page] != nil }

    func release(page: Int) {
        waiting.removeValue(forKey: page)?.resume()
    }

    func search(query: String, kind: MediaKind?, page: Int) async throws -> SearchPage {
        if gatedPages.contains(page) {
            await withCheckedContinuation { waiting[page] = $0 }
        }
        return try await stub.search(query: query, kind: kind, page: page)
    }

    func detail(for id: MediaID) async throws -> MediaDetail { try await stub.detail(for: id) }
    func creator(for id: CreatorID) async throws -> CreatorDetail { try await stub.creator(for: id) }
    func works(by id: CreatorID, page: Int) async throws -> SearchPage { try await stub.works(by: id, page: page) }
    func items(for ids: [MediaID]) async throws -> [MediaID: MediaItem] { try await stub.items(for: ids) }
}
