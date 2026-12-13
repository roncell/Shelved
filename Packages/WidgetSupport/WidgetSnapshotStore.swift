import Foundation

/// Reads and writes the `WidgetSnapshot` file. The app writes, the widget reads.
public nonisolated struct WidgetSnapshotStore: Sendable {
    /// Must match the App Group in both targets' entitlements.
    public static let appGroupID = "group.com.rohansubramaniam.Shelved"
    static let filename = "widget-snapshot.json"

    public let fileURL: URL

    /// Any folder; tests pass a temporary one.
    public init(directory: URL) {
        fileURL = directory.appending(path: Self.filename)
    }

    /// The shared App Group folder, or nil if the entitlement is missing
    /// (then there's simply no widget data, rather than a crash).
    public static func appGroup() -> WidgetSnapshotStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
            .map(WidgetSnapshotStore.init(directory:))
    }

    /// nil when nothing has been written yet or the file is unreadable.
    public func read() -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? Self.decoder.decode(WidgetSnapshot.self, from: data)
    }

    /// Atomic, so the widget never reads a half-written file.
    public func write(_ snapshot: WidgetSnapshot) throws {
        try Self.encoder.encode(snapshot).write(to: fileURL, options: .atomic)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
