import Foundation
import Testing
@testable import HealthCore

struct WidgetTests {
    private let item = WidgetSnapshot.Item(id: "sleep", name: "Sleep", value: "7 h 10 min", when: "Last night", symbol: "moon", tint: .violet, recent: [])

    @Test func oldFiguresSayWhichDayTheyAreFrom() {
        let snapshot = WidgetSnapshot(day: Day(2026, 3, 4), isSample: false, items: [item])
        #expect(snapshot.when(item, on: Day(2026, 3, 4)) == "Last night")
        #expect(snapshot.when(item, on: Day(2026, 3, 6)) == "As of \(Day(2026, 3, 4).short)")
    }

    /// SideStore signs with its own version of the group name, and records it in the profile it leaves in the app.
    @Test func findsTheGroupNameTheSigningToolChose() {
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>Entitlements</key><dict>
        <key>com.apple.security.application-groups</key><array><string>group.other.TEAM</string><string>group.app.cairn.TEAM</string></array>
        </dict></dict></plist>
        """
        let profile = Data([0x30, 0x82, 0xFF, 0x00]) + Data(plist.utf8) + Data([0xA0, 0x82, 0xFE])
        #expect(SharedFolder.groups(like: "group.app.cairn", inProfile: profile) == ["group.app.cairn.TEAM"])
    }

    @Test func aProfileWithoutGroupsGivesNone() {
        #expect(SharedFolder.groups(like: "group.app.cairn", inProfile: Data("nothing".utf8)).isEmpty)
    }
}
