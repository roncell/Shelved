import DesignSystem
import HomeFeature
import LibraryFeature
import Navigation
import SearchFeature
import SettingsFeature
import StatsFeature
import SwiftUI

struct RootTabView: View {
    @State private var coordinator = TabCoordinator()
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system
    @Environment(Dependencies.self) private var dependencies
    @State private var isShowingTemporaryLibraryAlert = false

    var body: some View {
        // A custom binding lets us see *every* tap, including a re-tap on the
        // current tab, which is how we trigger pop-to-root.
        let selection = Binding<AppTab>(
            get: { coordinator.selectedTab },
            set: { coordinator.select($0) }
        )

        TabView(selection: selection) {
            ForEach(AppTab.allCases) { tab in
                TabStack(tab: tab, router: coordinator.router(for: tab))
                    .tabItem { Label(tab.title, systemImage: tab.systemImage) }
                    .tag(tab)
            }
        }
        .preferredColorScheme(appearance.colorScheme)
        // shelved://… links from the widget, Safari, or another app.
        // Unknown or malformed links are ignored rather than half-applied.
        .onOpenURL { url in
            if let link = DeepLink(url: url) {
                coordinator.open(link)
            }
        }
        // Once per launch. The app still works for searching, so it's a
        // warning, not a blocking screen.
        .onAppear { isShowingTemporaryLibraryAlert = dependencies.libraryIsTemporary }
        .alert("Your library couldn't be opened", isPresented: $isShowingTemporaryLibraryAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your saved items are still on this iPhone, but this version of Shelved can't read them. Anything you add now won't be kept after you quit. Updating the app may fix this.")
        }
    }
}

/// One tab's `NavigationStack`, bound to that tab's router.
private struct TabStack: View {
    let tab: AppTab
    @Bindable var router: Router
    @Environment(Dependencies.self) private var dependencies

    var body: some View {
        NavigationStack(path: $router.path) {
            rootView
                .withRouteDestinations()
        }
        // Screens inside this stack read the router with @Environment(Router.self).
        .environment(router)
    }

    @ViewBuilder
    private var rootView: some View {
        switch tab {
        case .home: HomeView(library: dependencies.library)
        case .search: SearchView(catalog: dependencies.catalog, series: dependencies.series)
        case .library: LibraryView(library: dependencies.library)
        case .stats: StatsView(library: dependencies.library)
        case .settings: SettingsView(library: dependencies.library, clearCaches: dependencies.clearCaches)
        }
    }
}

#Preview {
    RootTabView()
        .environment(Dependencies.preview())
}

#Preview("Library couldn't be opened") {
    RootTabView()
        .environment(Dependencies.preview(libraryIsTemporary: true))
}
