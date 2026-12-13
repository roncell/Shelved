import SwiftUI
import UniformTypeIdentifiers

/// An exported library as a file, for `.fileExporter`. Holds bytes that
/// were already encoded; the encoding itself lives in `LibraryArchiver`.
struct LibraryDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
