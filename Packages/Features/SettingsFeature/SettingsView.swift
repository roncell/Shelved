import Core
import Data
import DesignSystem
import Navigation
import SwiftUI

public struct SettingsView: View {
    @State private var viewModel: SettingsViewModel
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system
    @State private var isImporting = false

    /// `clearCaches` comes from the app: what to clear (URLCache, a series
    /// cache…) is the app's business, and features can't reach Networking.
    public init(library: any LibraryRepository, clearCaches: @escaping @MainActor () async -> Void) {
        _viewModel = State(initialValue: SettingsViewModel(library: library, clearCaches: clearCaches))
    }

    public var body: some View {
        List {
            Section(heading: "Appearance") {
                Picker("Appearance", selection: $appearance) {
                    ForEach(Appearance.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Section {
                Button("Export Library", systemImage: "square.and.arrow.up") {
                    Task { await viewModel.prepareExport() }
                }
                Button("Import Library", systemImage: "square.and.arrow.down") {
                    isImporting = true
                }
            } header: {
                SectionHeading(Text("Your Data"))
            } footer: {
                SectionFooter {
                    Text("Exports every shelf, rating, review and date as a JSON file. Importing adds what's missing and never removes anything.")
                }
            }
            .disabled(viewModel.isWorking)

            Section {
                Button("Clear Cache", systemImage: "trash") {
                    Task { await viewModel.clearCache() }
                }
            } footer: {
                SectionFooter {
                    Text("Frees space used by downloaded covers. Your library isn't affected.")
                }
            }

            Section(heading: "About") {
                LabeledContent { Text(Self.version).foregroundStyle(.secondaryText) } label: { Text("Version") }
                Text("Book data from Open Library. Series order from Wikidata.")
                // TMDB's terms require this notice in apps that use its API.
                Text("This product uses the TMDB API but is not endorsed or certified by TMDB.")
            }
        }
        .navigationTitle("Settings")
        .fileExporter(
            isPresented: Binding(
                get: { viewModel.exportDocument != nil },
                set: { if !$0 { viewModel.exportDocument = nil } }
            ),
            document: viewModel.exportDocument,
            contentType: .json,
            defaultFilename: viewModel.exportFilename
        ) { result in
            if case .failure(let error) = result {
                viewModel.errorMessage = error.userMessage
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): Task { await viewModel.importFile(at: url) }
            case .failure(let error): viewModel.errorMessage = error.userMessage
            }
        }
        .alert(
            "Done",
            isPresented: Binding(get: { viewModel.message != nil }, set: { if !$0 { viewModel.message = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.message ?? "")
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    /// "0.1 (1)", from the app's Info.plist.
    private static var version: String {
        let info = Bundle.main.infoDictionary
        let marketing = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(marketing) (\(build))"
    }
}

#Preview {
    NavigationStack {
        SettingsView(library: InMemoryLibraryRepository.preview(), clearCaches: {})
    }
}
