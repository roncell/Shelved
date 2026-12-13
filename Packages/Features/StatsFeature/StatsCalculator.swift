import Core
import Foundation

/// Turns library items into `LibraryStats`. Pure: same input, same output,
/// so every rule (what counts as "this year", how streaks work) is unit
/// tested without a store or a screen.
///
/// "Finished" means the item has a finish date, wherever it's shelved: the
/// date is what places it in a month. Streaks count *months*, not days:
/// nobody finishes a book every day, and a daily streak would always be 0.
nonisolated enum StatsCalculator {
    static func stats(
        for items: [LibraryItem],
        inProgressShelf: ShelfID?,
        now: Date,
        calendar: Calendar
    ) -> LibraryStats {
        let finishDates = items.compactMap(\.log.finishedAt)
        let finishedMonths = Set(finishDates.map { startOfMonth($0, calendar) })
        let thisMonth = startOfMonth(now, calendar)

        let ratingValues = items.compactMap(\.log.rating)
        let averageRating = ratingValues.isEmpty
            ? nil
            : ratingValues.map(\.stars).reduce(0, +) / Double(ratingValues.count)

        return LibraryStats(
            totalItems: items.count,
            finishedThisYear: items.finishedCount(inYearOf: now, calendar: calendar),
            inProgress: inProgressShelf.map { shelf in items.filter { $0.shelfID == shelf }.count } ?? 0,
            averageRating: averageRating,
            finishedPerMonth: lastTwelveMonths(endingAt: thisMonth, calendar).map { month in
                LibraryStats.MonthCount(
                    month: month,
                    count: finishDates.filter { calendar.isDate($0, equalTo: month, toGranularity: .month) }.count
                )
            },
            ratings: (1...Rating.maxHalfStars).compactMap(Rating.init(halfStars:)).map { rating in
                LibraryStats.RatingCount(rating: rating, count: ratingValues.filter { $0 == rating }.count)
            },
            kinds: Dictionary(grouping: items, by: \.media.kind)
                .map { LibraryStats.KindCount(kind: $0.key, count: $0.value.count) }
                .sorted { ($0.count, $1.kind.rawValue) > ($1.count, $0.kind.rawValue) },
            currentStreak: currentStreak(finishedMonths, thisMonth: thisMonth, calendar),
            longestStreak: longestStreak(finishedMonths, calendar)
        )
    }

    /// Counting back from this month. A month that's still running doesn't
    /// break the streak by being empty *yet*: then the count starts at last month.
    static func currentStreak(_ months: Set<Date>, thisMonth: Date, _ calendar: Calendar) -> Int {
        var month = months.contains(thisMonth) ? thisMonth : previous(thisMonth, calendar)
        var streak = 0
        while months.contains(month) {
            streak += 1
            month = previous(month, calendar)
        }
        return streak
    }

    static func longestStreak(_ months: Set<Date>, _ calendar: Calendar) -> Int {
        var longest = 0
        // Only start counting at the first month of a run.
        for month in months where !months.contains(previous(month, calendar)) {
            var length = 1
            var next = calendar.date(byAdding: .month, value: 1, to: month) ?? month
            while months.contains(next) {
                length += 1
                next = calendar.date(byAdding: .month, value: 1, to: next) ?? next
            }
            longest = max(longest, length)
        }
        return longest
    }

    private static func lastTwelveMonths(endingAt thisMonth: Date, _ calendar: Calendar) -> [Date] {
        (0..<12).reversed().compactMap { calendar.date(byAdding: .month, value: -$0, to: thisMonth) }
    }

    private static func startOfMonth(_ date: Date, _ calendar: Calendar) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date
    }

    private static func previous(_ month: Date, _ calendar: Calendar) -> Date {
        calendar.date(byAdding: .month, value: -1, to: month) ?? month
    }
}
