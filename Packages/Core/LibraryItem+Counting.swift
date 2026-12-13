import Foundation

extension Collection where Element == LibraryItem {
    /// Items with a finish date in the same calendar year as `date`.
    /// Shared so Home's "finished this year" and Stats' agree.
    public func finishedCount(inYearOf date: Date, calendar: Calendar) -> Int {
        filter { item in
            item.log.finishedAt.map { calendar.isDate($0, equalTo: date, toGranularity: .year) } ?? false
        }.count
    }
}
