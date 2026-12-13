import Core
import Foundation

public nonisolated enum LibraryArchiveError: UserFacingError, Equatable {
    /// Written by a newer app version.
    case unsupportedVersion(Int)
    /// Not JSON, or not a Shelved export.
    case unreadable

    public var userFacingMessage: String? {
        switch self {
        case .unsupportedVersion:
            String(localized: "This file was exported by a newer version of Shelved. Update the app and try again.")
        case .unreadable:
            String(localized: "This file isn't a Shelved library export.")
        }
    }
}
