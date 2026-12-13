import SwiftUI

/// Owns which tab is selected plus one `Router` per tab.
///
/// Each tab keeps its own stack, so switching from Search (3 screens deep)
/// to Library and back leaves you where you were — the behavior users expect.
@MainActor
@Observable
public final class TabCoordinator {
    public private(set) var selectedTab: AppTab = .home
    private let routers: [AppTab: Router]

    public init() {
        var routers: [AppTab: Router] = [:]
        for tab in AppTab.allCases { routers[tab] = Router() }
        self.routers = routers
    }

    public func router(for tab: AppTab) -> Router {
        // Every case is created in init, so this lookup always succeeds.
        // A fallback keeps us free of force unwraps.
        routers[tab] ?? Router()
    }

    /// Shows a deep link: switches to its tab and replaces that tab's stack
    /// with the link's screens. Other tabs keep their stacks.
    public func open(_ link: DeepLink) {
        selectedTab = link.tab
        router(for: link.tab).setStack(link.routes)
    }

    /// Called whenever the user taps a tab, including the one already selected.
    public func select(_ tab: AppTab) {
        if tab == selectedTab {
            router(for: tab).popToRoot()
        }
        selectedTab = tab
    }
}
