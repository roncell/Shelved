import Foundation

extension SeriesID {
    /// A stable string form, like `MediaID.storageKey`: "wikidata:Q45875".
    /// Used in deep links.
    public nonisolated var storageKey: String {
        switch self {
        case .wikidata(let qid): "wikidata:\(qid)"
        }
    }

    public nonisolated init?(storageKey: String) {
        let parts = storageKey.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, !parts[1].isEmpty else { return nil }
        switch parts[0] {
        case "wikidata":
            // Q followed by digits, so a bad deep link fails here, not at the network.
            guard parts[1].wholeMatch(of: /Q[0-9]+/) != nil else { return nil }
            self = .wikidata(parts[1])
        default: return nil
        }
    }
}
