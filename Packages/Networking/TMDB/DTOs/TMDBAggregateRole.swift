import Foundation

/// One character an actor played in a show, from `aggregate_credits`.
nonisolated struct TMDBAggregateRole: Decodable, Sendable {
    let character: String?
    let episodeCount: Int?

    nonisolated enum CodingKeys: String, CodingKey {
        case character
        case episodeCount = "episode_count"
    }
}
