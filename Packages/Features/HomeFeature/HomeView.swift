import Core
import Data
import DesignSystem
import Navigation
import SwiftUI

public struct HomeView: View {
    @Environment(Router.self) private var router
    @State private var viewModel: HomeViewModel

    public init(library: any LibraryRepository) {
        _viewModel = State(initialValue: HomeViewModel(library: library))
    }

    public var body: some View {
        content
            .navigationTitle("Home")
            .task { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .failed(let error):
            ContentUnavailableView {
                Label("Couldn't load your library", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error.userMessage)
            } actions: {
                Button("Try Again") {
                    Task { await viewModel.load() }
                }
            }

        case .loaded(let dashboard) where dashboard.isEmpty:
            ContentUnavailableView(
                "Your library is empty",
                systemImage: "books.vertical",
                description: Text("Find books, films and shows in Search, then add them to a shelf.")
            )

        case .loaded(let dashboard):
            List {
                Section {
                    LabeledContent {
                        Text(dashboard.finishedThisYear, format: .number)
                            .font(.title3.bold().monospacedDigit())
                    } label: {
                        Text("Finished this year")
                    }
                    LabeledContent {
                        Text(dashboard.totalItems, format: .number)
                            .font(.title3.bold().monospacedDigit())
                    } label: {
                        Text("In your library")
                    }
                }
                .accessibilityElement(children: .combine)

                itemSection("Reading & Watching", items: dashboard.current, empty: "Nothing in progress. Move something to In Progress to see it here.")
                itemSection("Recently Added", items: dashboard.recent, empty: nil)
            }
        }
    }

    @ViewBuilder
    private func itemSection(_ title: LocalizedStringKey, items: [Core.LibraryItem], empty: LocalizedStringKey?) -> some View {
        if !items.isEmpty || empty != nil {
            Section(heading: title) {
                if items.isEmpty, let empty {
                    Text(empty)
                        .foregroundStyle(.secondaryText)
                }
                ForEach(items) { item in
                    Button {
                        router.push(.itemDetail(item.id))
                    } label: {
                        LibraryItemRow(item: item)
                    }
                    // Buttons tint their labels; keep rows in the normal text color.
                    .foregroundStyle(.primary)
                    .accessibilityHint(Text("Opens details"))
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        HomeView(library: InMemoryLibraryRepository.preview())
    }
    .environment(Router())
}

#Preview("Empty") {
    NavigationStack {
        HomeView(library: InMemoryLibraryRepository())
    }
    .environment(Router())
}
