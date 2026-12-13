import SwiftUI
import WidgetKit

/// The widget extension's entry point. One widget for now; a bundle makes
/// adding a second (say, a stats widget) a one-line change.
@main
struct ShelvedWidgetBundle: WidgetBundle {
    var body: some Widget {
        CurrentItemsWidget()
    }
}
