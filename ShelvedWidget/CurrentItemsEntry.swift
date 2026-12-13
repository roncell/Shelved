import WidgetKit
import WidgetSupport

/// One moment on the widget's timeline: the items to show at `date`.
struct CurrentItemsEntry: TimelineEntry {
    let date: Date
    let items: [WidgetItem]

    static let sample = CurrentItemsEntry(date: .now, items: [
        WidgetItem(id: "openlibrary:work:OL893414W", title: "Dune", creators: "Frank Herbert",
                   progress: "Page 212 of 617", fraction: 212.0 / 617.0, symbol: "book", url: nil),
        WidgetItem(id: "tmdb:show:95396", title: "Severance", creators: "Dan Erickson",
                   progress: "Episode 3 of 9", fraction: 3.0 / 9.0, symbol: "tv", url: nil),
        WidgetItem(id: "openlibrary:work:OL59800W", title: "The Left Hand of Darkness", creators: "Ursula K. Le Guin",
                   progress: nil, fraction: nil, symbol: "book", url: nil),
    ])
}
