import Foundation

/// A cast member across every season of a show. Unlike a film's cast, one
/// actor can have several roles, each with an episode count.
nonisolated struct TMDBAggregateCastMember: Decodable, Sendable {
    let id: Int
    let name: String
    let roles: [TMDBAggregateRole]?
    /// Billing order across the whole show: 0 is the lead.
    let order: Int?
}
