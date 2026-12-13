import SwiftUI

/// Light, dark, or follow the system. Chosen in Settings, applied by the
/// app's root view; both read it from `UserDefaults` under `storageKey`.
///
/// Public (unlike the rest of DesignSystem) because the app target applies it.
public enum Appearance: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark

    public static let storageKey = "appearance"

    public var id: String { rawValue }

    public var title: LocalizedStringResource {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// nil lets the system decide.
    public var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
