import Foundation

/// The `aggregate_credits` block on a show: the cast of *every* season.
/// A show's plain `credits` only list the latest season, so an actor who
/// left in season 1 would be missing.
nonisolated struct TMDBAggregateCredits: Decodable, Sendable {
    let cast: [TMDBAggregateCastMember]?
}
