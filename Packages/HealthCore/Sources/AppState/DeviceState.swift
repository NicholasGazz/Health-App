import Foundation
import HealthCore

public enum DataFrom: String, Codable, Sendable, CaseIterable { case appleHealth = "Apple Health", exportFile = "Export file", sample = "Sample data" }

/// Facts about this phone. They are not part of a backup.
public struct DeviceState: Codable, Sendable {
    public var dataFrom: DataFrom?
    public var zones: TimeZoneHistory
    public var asked: Set<Metric.Category> = []
    /// Messages already given, oldest first.
    public var told: [String] = []
    public var lastBackup: Date?
    /// The folder chosen for backups.
    public var backupFolder: Data?
    public init(zone: TimeZone) { zones = TimeZoneHistory(zone) }
}

/// Small JSON files in the app's own folder.
struct Files: Sendable {
    let folder: URL
    init(_ folder: URL) {
        self.folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    func read<T: Decodable>(_ name: String, _ type: T.Type = T.self) -> T? {
        guard let data = try? Data(contentsOf: folder.appending(path: name)) else { return nil }
        if let value = try? JSONDecoder().decode(T.self, from: data) { return value }
        // Damaged. Keep it aside instead of writing over it.
        try? FileManager.default.moveItem(at: folder.appending(path: name), to: folder.appending(path: name + ".damaged"))
        return nil
    }
    func write(_ value: some Encodable, _ name: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        #if os(iOS)
        try? data.write(to: folder.appending(path: name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try? data.write(to: folder.appending(path: name), options: .atomic)
        #endif
    }
}
