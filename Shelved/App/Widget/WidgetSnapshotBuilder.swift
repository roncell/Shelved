import Core
import Foundation
import Navigation
import WidgetSupport

/// Turns library items into the widget's snapshot: the words, numbers and
/// links the widget shows, worked out here so the widget needs no domain code.
nonisolated enum WidgetSnapshotBuilder {
    /// The medium widget shows three; a few spare costs nothing.
    static let maxItems = 6

    static func snapshot(from items: [LibraryItem], inProgressShelf: ShelfID?, now: Date) -> WidgetSnapshot {
        let current = items
            .filter { $0.shelfID == inProgressShelf }
            .sorted { ($0.log.startedAt ?? $0.addedAt) > ($1.log.startedAt ?? $1.addedAt) }
            .prefix(maxItems)
        return WidgetSnapshot(generatedAt: now, items: current.map(widgetItem(from:)))
    }

    static func widgetItem(from item: LibraryItem) -> WidgetItem {
        let log = item.log
        let fraction: Double? = if let progress = log.progress, let total = log.progressTotal, total > 0 {
            min(max(Double(progress) / Double(total), 0), 1)
        } else {
            nil
        }
        return WidgetItem(
            id: item.id.storageKey,
            title: item.media.title,
            creators: item.media.creators.map(\.name).formatted(.list(type: .and)),
            progress: item.media.kind.progressText(log.progress, total: log.progressTotal),
            fraction: item.media.kind.tracksProgress ? fraction : nil,
            symbol: symbol(for: item.media.kind),
            url: DeepLink(tab: .home, routes: [.itemDetail(item.id)]).url
        )
    }

    private static func symbol(for kind: MediaKind) -> String {
        switch kind {
        case .book: "book"
        case .film: "film"
        case .show: "tv"
        }
    }
}
