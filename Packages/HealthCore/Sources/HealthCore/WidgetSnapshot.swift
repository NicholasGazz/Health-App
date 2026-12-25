import Foundation

/// The few finished lines a widget shows. The app writes them, because a widget cannot read Apple Health itself while the phone is locked.
public struct WidgetSnapshot: Hashable, Codable, Sendable {
    public struct Item: Hashable, Codable, Sendable, Identifiable {
        public var id: String
        public var name: String
        public var value: String
        public var when: String
        public var symbol: String
        public var tint: Tint
        /// The last two weeks, oldest first.
        public var recent: [Double?]
        public init(id: String, name: String, value: String, when: String, symbol: String, tint: Tint, recent: [Double?]) {
            self.id = id; self.name = name; self.value = value; self.when = when; self.symbol = symbol; self.tint = tint; self.recent = recent
        }
    }
    public var day: Day
    public var isSample: Bool
    public var items: [Item]
    public init(day: Day, isSample: Bool, items: [Item]) { self.day = day; self.isSample = isSample; self.items = items }

    public static let fileName = "widget.json"
    public func data() throws -> Data { try JSONEncoder().encode(self) }
    public static func read(_ data: Data) -> WidgetSnapshot? { try? JSONDecoder().decode(WidgetSnapshot.self, from: data) }
}

extension WidgetSnapshot {
    /// The app writes this only when it runs, so figures from an earlier day must not still say "Today".
    public func when(_ item: Item, on today: Day) -> String { day == today ? item.when : "As of \(day.short)" }
}

/// Finds the folder the app and its widget share.
public enum SharedFolder {
    /// The matching group names in a signing profile, which is a signed wrapper around a property list.
    public static func groups(like wanted: String, inProfile profile: Data) -> [String] {
        guard let start = profile.range(of: Data("<?xml".utf8))?.lowerBound,
              let end = profile.range(of: Data("</plist>".utf8), in: start..<profile.endIndex)?.upperBound,
              let plist = try? PropertyListSerialization.propertyList(from: profile[start..<end], format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String] else { return [] }
        return groups.filter { $0.hasPrefix(wanted) }
    }

    #if canImport(Darwin)
    /// Nil when the app was signed without a shared folder. The widget then asks for the app to be opened.
    public static func url(_ group: String) -> URL? {
        let profile = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision").flatMap { try? Data(contentsOf: $0) } ?? Data()
        return (groups(like: group, inProfile: profile) + [group]).lazy.compactMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }.first
    }
    #endif
}
