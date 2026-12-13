import Core
import SwiftUI

/// A saved item: the usual media row plus your stars and progress.
/// Shared by the Library and Home features.
package struct LibraryItemRow: View {
    /// `Core.` because SwiftUI also has a `LibraryItem` (for Xcode's
    /// library). Inside the app target our own type shadowed it; across
    /// modules the two imports tie, so the name has to say which one.
    let item: Core.LibraryItem

    package init(item: Core.LibraryItem) {
        self.item = item
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            MediaItemRow(item: item.media)
            if item.log.rating != nil || progressText != nil {
                HStack(spacing: 8) {
                    if item.log.rating != nil {
                        RatingView(rating: item.log.rating)
                    }
                    if let progressText {
                        Text(progressText)
                            .font(.caption)
                            .foregroundStyle(.secondaryText)
                    }
                }
                // Line up under the title, past the 44pt cover + 12pt spacing.
                .padding(.leading, 56)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var progressText: String? {
        item.media.kind.progressText(item.log.progress, total: item.log.progressTotal)
    }
}

#Preview {
    // DesignSystem doesn't depend on Data, so the item is built here.
    let item = Core.LibraryItem(
        media: MediaItem(id: .openLibraryWork("OL893414W"), kind: .book, title: "Dune",
                         creators: [CreatorSummary(id: .openLibraryAuthor("OL79034A"), name: "Frank Herbert")],
                         coverURL: nil, year: 1965),
        shelfID: ShelfID(rawValue: UUID()), shelfName: "In Progress",
        log: ReadingLog(rating: Rating(stars: 4.5), progress: 212, progressTotal: 617),
        addedAt: .now
    )
    List { LibraryItemRow(item: item) }
}
