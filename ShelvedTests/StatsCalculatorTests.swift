import Foundation
import Testing
@testable import Core
@testable import Data
@testable import StatsFeature

/// The rules behind the Stats screen, on a fixed calendar and "now" so
/// months and years don't depend on when or where the test runs.
struct StatsCalculatorTests {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    static func date(_ year: Int, _ month: Int, _ day: Int = 15) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }

    /// "Now" is 15 November 2026.
    let now = date(2026, 11)
    let inProgress = ShelfID(rawValue: UUID())
    let elsewhere = ShelfID(rawValue: UUID())

    func item(
        _ number: Int, kind: MediaKind = .book, on shelf: ShelfID? = nil,
        finished: Date? = nil, stars: Double? = nil
    ) -> LibraryItem {
        let id: MediaID = kind == .book ? .openLibraryWork("OL\(number)W") : .tmdbFilm(number)
        return LibraryItem(
            media: MediaItem(id: id, kind: kind, title: "Item \(number)", creators: [], coverURL: nil, year: nil),
            shelfID: shelf ?? elsewhere, shelfName: "",
            log: ReadingLog(rating: stars.flatMap(Rating.init(stars:)), finishedAt: finished),
            addedAt: now
        )
    }

    func stats(_ items: [LibraryItem]) -> LibraryStats {
        StatsCalculator.stats(for: items, inProgressShelf: inProgress, now: now, calendar: Self.calendar)
    }

    @Test func emptyLibrary() {
        let result = stats([])
        #expect(result.totalItems == 0)
        #expect(result.averageRating == nil)
        #expect(result.finishedPerMonth.count == 12)
        #expect(!result.hasFinished)
        #expect(!result.hasRatings)
        #expect(result.ratings.count == 10)   // the axis is always 0.5…5
    }

    @Test func countsFinishedThisYearOnly() {
        let result = stats([
            item(1, finished: Self.date(2026, 1)),
            item(2, finished: Self.date(2026, 11)),
            item(3, finished: Self.date(2025, 12)),   // last year
            item(4),                                 // not finished
        ])
        #expect(result.finishedThisYear == 2)
        #expect(result.totalItems == 4)
    }

    @Test func monthsAreTheLastTwelveOldestFirst() {
        let result = stats([
            item(1, finished: Self.date(2026, 11, 1)),
            item(2, finished: Self.date(2026, 11, 30)),
            item(3, finished: Self.date(2025, 12)),
            item(4, finished: Self.date(2025, 11)),   // 13 months ago: outside the chart
        ])
        #expect(result.finishedPerMonth.first?.month == Self.date(2025, 12, 1))
        #expect(result.finishedPerMonth.last?.month == Self.date(2026, 11, 1))
        #expect(result.finishedPerMonth.map(\.count) == [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2])
    }

    @Test func averageAndDistribution() throws {
        let result = stats([item(1, stars: 4), item(2, stars: 5), item(3, stars: 4), item(4)])
        #expect(result.averageRating == 13.0 / 3.0)
        let fourStars = try #require(result.ratings.first { $0.rating == Rating(stars: 4) })
        #expect(fourStars.count == 2)
    }

    @Test func inProgressCountsTheShelf() {
        let result = stats([item(1, on: inProgress), item(2, on: inProgress), item(3)])
        #expect(result.inProgress == 2)
    }

    @Test func kindsMostFirst() {
        let result = stats([item(1), item(2, kind: .film), item(3, kind: .film)])
        #expect(result.kinds.map(\.kind) == [.film, .book])
    }

    /// November has nothing yet, but the month isn't over: Sep + Oct still count.
    @Test func currentStreakSurvivesAnEmptyCurrentMonth() {
        let result = stats([item(1, finished: Self.date(2026, 9)), item(2, finished: Self.date(2026, 10))])
        #expect(result.currentStreak == 2)
    }

    @Test func currentStreakBreaksOnAMissedMonth() {
        let result = stats([item(1, finished: Self.date(2026, 8)), item(2, finished: Self.date(2026, 9))])
        #expect(result.currentStreak == 0)   // nothing in October
        #expect(result.longestStreak == 2)
    }

    @Test func longestStreakAcrossAYearBoundary() {
        let result = stats([
            item(1, finished: Self.date(2025, 11)),
            item(2, finished: Self.date(2025, 12)),
            item(3, finished: Self.date(2026, 1)),
            item(4, finished: Self.date(2026, 3)),
            item(5, finished: Self.date(2026, 11)),
        ])
        #expect(result.longestStreak == 3)
        #expect(result.currentStreak == 1)
    }
}
