import Foundation
import HealthCore

/// The file the app leaves for its widget.
enum WidgetLink {
    static let kind = "Overview"
    private static let group = "group.app.cairn.shared"
    private static var file: URL? { SharedFolder.url(group)?.appending(path: WidgetSnapshot.fileName) }

    static func read() -> WidgetSnapshot? { file.flatMap { try? Data(contentsOf: $0) }.flatMap(WidgetSnapshot.read) }

    /// True when the widget has something new to show.
    static func write(_ snapshot: WidgetSnapshot) -> Bool {
        guard let file, read() != snapshot, let data = try? snapshot.data() else { return false }
        // Readable after the first unlock, so the Lock Screen widget still works.
        return (try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil
    }
}
