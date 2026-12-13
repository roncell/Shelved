import Core
import Data
import DesignSystem
import Navigation
import SwiftUI

/// Your rating, progress, dates, and review for a saved item, with a way to edit them.
struct YourNotesSection: View {
    let item: Core.LibraryItem
    let onEdit: () -> Void

    private var log: ReadingLog { item.log }

    var body: some View {
        Section(heading: "Your Notes") {
            if log.isEmpty {
                Button("Rate, review, or add notes", systemImage: "square.and.pencil", action: onEdit)
            } else {
                if log.rating != nil {
                    RatingView(rating: log.rating, size: .body)
                }
                if let progress = item.media.kind.progressText(log.progress, total: log.progressTotal) {
                    LabeledContent { Text(progress).foregroundStyle(.secondaryText) } label: { Text("Progress") }
                }
                if let startedAt = log.startedAt {
                    LabeledContent { dateText(startedAt) } label: { Text("Started") }
                }
                if let finishedAt = log.finishedAt {
                    LabeledContent { dateText(finishedAt) } label: { Text("Finished") }
                }
                if !log.review.isEmpty {
                    ExpandableText(log.review, collapsedLineLimit: 4)
                }
                Button("Edit", systemImage: "square.and.pencil", action: onEdit)
            }
        }
    }

    /// Values in `secondaryText`, not LabeledContent's default gray, which
    /// falls just short of WCAG contrast (found by the accessibility audit).
    private func dateText(_ date: Date) -> some View {
        Text(date, format: .dateTime.day().month().year())
            .foregroundStyle(.secondaryText)
    }
}

#Preview {
    let library = InMemoryLibraryRepository.preview()
    let saved = try? library.item(for: PreviewCatalog.items[0].id)
    return List {
        if let saved {
            YourNotesSection(item: saved) {}
        }
    }
}
