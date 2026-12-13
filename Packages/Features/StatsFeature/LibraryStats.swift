import Core
import Foundation

/// Everything the Stats screen shows, worked out from the library.
///
/// A plain value with no dates hidden inside formatters: the calculator
/// decides *what* the numbers are, the view decides how they look.
nonisolated struct LibraryStats: Equatable, Sendable {
    struct MonthCount: Identifiable, Equatable, Sendable {
        /// The first instant of the month, in the calculator's calendar.
        let month: Date
        let count: Int
        var id: Date { month }
    }

    struct RatingCount: Identifiable, Equatable, Sendable {
        let rating: Rating
        let count: Int
        var id: Int { rating.halfStars }
    }

    struct KindCount: Identifiable, Equatable, Sendable {
        let kind: MediaKind
        let count: Int
        var id: MediaKind { kind }
    }

    let totalItems: Int
    let finishedThisYear: Int
    let inProgress: Int
    /// nil when nothing is rated.
    let averageRating: Double?
    /// The last 12 months, oldest first, including months with nothing finished.
    let finishedPerMonth: [MonthCount]
    /// Every half-star step from 0.5 to 5, so the chart's axis never jumps.
    let ratings: [RatingCount]
    /// Kinds that appear in the library, most first.
    let kinds: [KindCount]
    /// Months in a row, up to now, with at least one thing finished.
    let currentStreak: Int
    let longestStreak: Int

    var hasRatings: Bool { ratings.contains { $0.count > 0 } }
    var hasFinished: Bool { finishedPerMonth.contains { $0.count > 0 } || longestStreak > 0 }
}
