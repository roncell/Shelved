import Foundation
@testable import Core
@testable import Data

/// Fails its first few membership lookups, then answers. For testing that a
/// failed lookup is retried rather than remembered.
actor FlakySeriesCatalog: SeriesCatalog {
    private var failuresLeft: Int
    private let membershipResult: SeriesMembership?

    init(failures: Int, then membership: SeriesMembership?) {
        failuresLeft = failures
        membershipResult = membership
    }

    func membership(of item: MediaItem) async throws -> SeriesMembership? {
        if failuresLeft > 0 {
            failuresLeft -= 1
            throw URLError(.timedOut)
        }
        return membershipResult
    }

    func series(_ id: SeriesID) async throws -> Series {
        throw URLError(.fileDoesNotExist)
    }
}
