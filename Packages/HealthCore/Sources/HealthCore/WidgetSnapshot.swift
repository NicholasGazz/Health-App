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
