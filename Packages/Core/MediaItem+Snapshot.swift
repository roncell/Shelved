import Foundation

extension MediaItem {
    /// This item as a fresh snapshot over `saved`, keeping saved details the
    /// new one lacks. A detail screen's year comes from a different Open
    /// Library field than a search result's, so re-saving from there could
    /// otherwise wipe a year (or cover, or authors) the library already had.
    public func snapshot(over saved: MediaItem) -> MediaItem {
        MediaItem(
            id: id, kind: kind, title: title,
            creators: creators.isEmpty ? saved.creators : creators,
            coverURL: coverURL ?? saved.coverURL,
            year: year ?? saved.year
        )
    }
}
