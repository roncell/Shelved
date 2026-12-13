import Foundation
import Testing
@testable import Core
@testable import Data

/// Pure value types: no store, no network, no main actor.
struct RatingTests {
    @Test(arguments: [
        (3.5, 7),
        (3.3, 7),    // rounds to the nearest half
        (3.2, 6),
        (0.5, 1),
        (5.0, 10),
    ] as [(Double, Int)])
    func roundsToHalfStars(stars: Double, expected: Int) {
        #expect(Rating(stars: stars)?.halfStars == expected)
    }

    @Test(arguments: [0.0, 0.2, 5.5, -1.0])
    func rejectsOutOfRange(stars: Double) {
        #expect(Rating(stars: stars) == nil)
    }
}

struct StorageKeyTests {
    @Test func mediaIDRoundTrips() {
        let id = MediaID.openLibraryWork("OL893414W")
        #expect(id.storageKey == "openlibrary:work:OL893414W")
        #expect(MediaID(storageKey: id.storageKey) == id)
    }

    @Test func creatorIDRoundTrips() {
        let id = CreatorID.openLibraryAuthor("OL79034A")
        #expect(CreatorID(storageKey: id.storageKey) == id)
    }

    /// Keys written by a future version (or corrupted) must not crash or
    /// turn into the wrong ID.
    @Test(arguments: [MediaID.tmdbFilm(550), .tmdbShow(1399), .openLibraryWork("OL1W")])
    func everyMediaIDRoundTrips(id: MediaID) {
        #expect(MediaID(storageKey: id.storageKey) == id)
    }

    @Test func seriesKeysRoundTripAndRejectNonQIDs() {
        #expect(SeriesID(storageKey: SeriesID.wikidata("Q45875").storageKey) == .wikidata("Q45875"))
        #expect(SeriesID(storageKey: "wikidata:foo") == nil)
        #expect(SeriesID(storageKey: "goodreads:Q1") == nil)
    }

    @Test func tmdbKeysAreReadable() {
        #expect(MediaID.tmdbFilm(550).storageKey == "tmdb:film:550")
        #expect(CreatorID(storageKey: "tmdb:person:287") == .tmdbPerson(287))
    }

    @Test(arguments: ["", "OL893414W", "openlibrary:work:", "tmdb:film:abc", "tmdb:movie:550", "openlibrary:author:OL1A"])
    func rejectsUnknownMediaKeys(key: String) {
        #expect(MediaID(storageKey: key) == nil)
    }
}

struct ReadingLogTests {
    private let monday = Date(timeIntervalSince1970: 1_700_000_000)
    private let friday = Date(timeIntervalSince1970: 1_700_345_600)

    @Test func startingSetsStartDate() {
        let log = ReadingLog().movedTo(.inProgress, at: monday)
        #expect(log.startedAt == monday)
        #expect(log.finishedAt == nil)
    }

    @Test func finishingKeepsExistingDates() {
        let started = ReadingLog(startedAt: monday)
        let finished = started.movedTo(.finished, at: friday)
        #expect(finished.startedAt == monday)
        #expect(finished.finishedAt == friday)

        // Moving to Finished again doesn't overwrite the user's date.
        #expect(finished.movedTo(.finished, at: .now).finishedAt == friday)
    }

    @Test func otherShelvesLeaveDatesAlone() {
        #expect(ReadingLog().movedTo(.wantTo, at: monday) == ReadingLog())
        #expect(ReadingLog().movedTo(nil, at: monday) == ReadingLog())
        // Custom shelves keep a finish date: people file finished books there.
        let finished = ReadingLog(startedAt: monday, finishedAt: friday)
        #expect(finished.movedTo(nil, at: .now) == finished)
    }

    /// Tapping Finished by mistake and moving back mustn't leave the book
    /// counted as finished in Stats.
    @Test func leavingFinishedClearsTheFinishDate() {
        let finished = ReadingLog(startedAt: monday, finishedAt: friday)
        #expect(finished.movedTo(.wantTo, at: .now).finishedAt == nil)
        #expect(finished.movedTo(.wantTo, at: .now).startedAt == monday)
    }

    /// A re-read starts again. Keeping the old finish date would put it
    /// before the new start date, and that log could never be saved.
    @Test func backToInProgressAfterFinishingStartsAgain() {
        let later = Date(timeIntervalSince1970: 1_800_000_000)
        let reread = ReadingLog(startedAt: monday, finishedAt: friday).movedTo(.inProgress, at: later)
        #expect(reread.startedAt == later)
        #expect(reread.finishedAt == nil)
        #expect(reread.validationErrors.isEmpty)
    }

    @Test func validation() {
        #expect(ReadingLog(progress: 50, progressTotal: 100).validationErrors.isEmpty)
        #expect(ReadingLog(progress: 150, progressTotal: 100).validationErrors.count == 1)
        #expect(ReadingLog(startedAt: friday, finishedAt: monday).validationErrors.count == 1)
        #expect(ReadingLog(progress: -5).validationErrors.count == 1)
        #expect(ReadingLog(progressTotal: 0).validationErrors.count == 1)
    }
}

struct SystemShelfTests {
    /// The fixed IDs are string literals; a typo would make `fixedID` fall
    /// back to a random UUID and bring back per-device shelves.
    @Test func fixedIDsAreStableAndDistinct() {
        let ids = SystemShelf.allCases.map(\.id)
        #expect(ids == SystemShelf.allCases.map(\.id))
        #expect(Set(ids).count == SystemShelf.allCases.count)
        #expect(SystemShelf.wantTo.id.rawValue.uuidString == "BD92BF61-B952-41DF-A999-835F36F9466A")
    }
}
