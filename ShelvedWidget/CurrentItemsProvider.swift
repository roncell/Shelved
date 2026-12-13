import WidgetKit
import WidgetSupport

/// Feeds the widget from the snapshot the app writes.
///
/// The timeline has a single entry and `.never` reloads: nothing changes on
/// its own over time. The app calls `WidgetCenter.reloadAllTimelines()`
/// whenever the library changes, which brings the widget back here.
struct CurrentItemsProvider: TimelineProvider {
    func placeholder(in context: Context) -> CurrentItemsEntry {
        .sample
    }

    func getSnapshot(in context: Context, completion: @escaping (CurrentItemsEntry) -> Void) {
        // The widget gallery shows sample data until there's something real.
        completion(context.isPreview ? .sample : currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CurrentItemsEntry>) -> Void) {
        completion(Timeline(entries: [currentEntry()], policy: .never))
    }

    private func currentEntry() -> CurrentItemsEntry {
        CurrentItemsEntry(date: .now, items: WidgetSnapshotStore.appGroup()?.read()?.items ?? [])
    }
}
