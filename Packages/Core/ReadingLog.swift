import Foundation

/// The user's own notes on an item: everything the review screen edits.
///
/// A value type, so the editor works on a *copy*. Nothing is saved until
/// the user taps Save, and backing out discards changes for free.
public nonisolated struct ReadingLog: Hashable, Sendable {
    public var rating: Rating?
    /// Empty means "no review". A non-optional String binds straight to a TextEditor.
    public var review: String = ""
    /// Pages for books (episodes for shows, in Phase 6).
    public var progress: Int?
    public var progressTotal: Int?
    public var startedAt: Date?
    public var finishedAt: Date?

    public init(
        rating: Rating? = nil, review: String = "", progress: Int? = nil, progressTotal: Int? = nil,
        startedAt: Date? = nil, finishedAt: Date? = nil
    ) {
        self.rating = rating
        self.review = review
        self.progress = progress
        self.progressTotal = progressTotal
        self.startedAt = startedAt
        self.finishedAt = finishedAt
    }

    public var isEmpty: Bool {
        self == ReadingLog()
    }

    /// Fills in dates the user would otherwise have to enter by hand:
    /// starting sets "started", finishing sets "finished".
    ///
    /// A finish date belongs to the Finished shelf. Leaving it for another
    /// built-in shelf clears the date, so an accidental tap on Finished
    /// doesn't linger in Stats, and moving a finished item back to In
    /// Progress starts it again (a re-read) with a fresh start date. Without
    /// that, "finished before started" would block saving the log. Custom
    /// shelves (`nil`) leave dates alone: people file finished books there.
    public func movedTo(_ shelf: SystemShelf?, at date: Date) -> ReadingLog {
        var log = self
        switch shelf {
        case .inProgress:
            log.startedAt = finishedAt == nil ? (startedAt ?? date) : date
            log.finishedAt = nil
        case .finished:
            log.finishedAt = finishedAt ?? date
        case .wantTo:
            log.finishedAt = nil
        case nil:
            break
        }
        return log
    }

    /// Problems that should block saving, in display order.
    public var validationErrors: [String] {
        var errors: [String] = []
        if let progress, progress < 0 {
            errors.append(String(localized: "Progress can't be negative."))
        }
        if let progressTotal, progressTotal < 1 {
            errors.append(String(localized: "The total must be at least 1."))
        }
        if let progress, let progressTotal, progress > progressTotal {
            errors.append(String(localized: "Current page is past the last page."))
        }
        if let startedAt, let finishedAt, finishedAt < startedAt {
            errors.append(String(localized: "Finish date is before the start date."))
        }
        return errors
    }
}
