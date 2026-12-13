import Core
import Data
import Foundation
import Observation

/// Export, import and cache clearing. Appearance needs no ViewModel: it's
/// one stored preference, bound straight to `@AppStorage` in the view.
@MainActor
@Observable
final class SettingsViewModel {
    /// Set when an export is ready; the view shows the save sheet.
    var exportDocument: LibraryDocument?
    /// "Imported 12 items…", shown in an alert.
    var message: String?
    var errorMessage: String?
    private(set) var isWorking = false

    private let library: any LibraryRepository
    private let clearCaches: @MainActor () async -> Void
    private let now: () -> Date
    private let timeZone: TimeZone

    init(
        library: any LibraryRepository,
        clearCaches: @escaping @MainActor () async -> Void,
        now: @escaping () -> Date = { .now },
        timeZone: TimeZone = .current
    ) {
        self.library = library
        self.clearCaches = clearCaches
        self.now = now
        self.timeZone = timeZone
    }

    var exportFilename: String {
        // Local time zone: the ISO 8601 style defaults to UTC, which would
        // date an evening export tomorrow for anyone west of Greenwich.
        "Shelved Library \(now().formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day()))"
    }

    func prepareExport() async {
        await work {
            let archive = try await LibraryArchiver.archive(of: library, now: now())
            exportDocument = LibraryDocument(data: try LibraryArchiver.encode(archive))
        }
    }

    /// From the file picker. Files outside the app's sandbox need
    /// security-scoped access for as long as they're being read.
    func importFile(at url: URL) async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            await importData(try Data(contentsOf: url))
        } catch {
            errorMessage = LibraryArchiveError.unreadable.userMessage
        }
    }

    func importData(_ data: Data) async {
        await work {
            let summary = try await LibraryArchiver.restore(try LibraryArchiver.decode(data), into: library)
            message = Self.describe(summary)
        }
    }

    func clearCache() async {
        await clearCaches()
        message = String(localized: "Cleared downloaded covers and responses.")
    }

    static func describe(_ summary: LibraryArchiver.ImportSummary) -> String {
        var parts = [inflected("Imported ^[\(summary.imported) item](inflect: true).")]
        if summary.alreadySaved > 0 {
            parts.append(inflected("Already in your library, left as is: ^[\(summary.alreadySaved) item](inflect: true)."))
        }
        if summary.skipped > 0 {
            parts.append(inflected("Skipped (unreadable): ^[\(summary.skipped) item](inflect: true)."))
        }
        return parts.joined(separator: " ")
    }

    /// `^[3 item](inflect: true)` → "3 items". Grammar agreement is applied
    /// by `AttributedString` (and SwiftUI's `Text`), not by `String(localized:)`.
    private static func inflected(_ resource: LocalizedStringResource) -> String {
        String(AttributedString(localized: resource).characters)
    }

    private func work(_ operation: () async throws -> Void) async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await operation()
        } catch {
            errorMessage = error.userMessage
        }
    }
}
