import Foundation
import Testing
@testable import HealthCore

@Suite struct EntryTests {
    private func typed(_ keys: String, decimals: Int = 1) -> NumberEntry {
        keys.reduce(into: NumberEntry(decimals: decimals)) { entry, key in entry.press(key == "<" ? .delete : key == "." ? .point : .digit(key.wholeNumberValue!)) }
    }
    @Test func digitsBuildANumber() {
        #expect(typed("78.1").text == "78.1" && typed("78.1").value == 78.1)
        #expect(typed("").value == nil && typed("").text == "0")
    }
    @Test func neverMoreDecimalsThanTheMetricHas() {
        #expect(typed("78.12").text == "78.1")
        #expect(typed("6.3", decimals: 0).text == "63")
    }
    @Test func aSecondPointAndLeadingZerosAreIgnored() {
        #expect(typed("1.2.3").text == "1.2")
        #expect(typed("007").text == "7" && typed(".5").text == "0.5")
    }
    @Test func deleteTakesOffTheLastKey() {
        #expect(typed("78.1<").text == "78." && typed("78.1<").value == 78)
        #expect(typed("7<<").text == "0")
    }
    @Test func stopsAtNineCharacters() { #expect(typed("12345678901").text.count == 9) }

    @Test func onlySomeMetricsCanBeTypedIn() {
        #expect(Metric.weight.canBeTyped && Metric.systolic.canBeTyped && Metric.water.canBeTyped)
        #expect(!Metric.bedtime.canBeTyped && !Metric.overnightHRV.canBeTyped && !Metric.exercise.canBeTyped && !Metric.diastolic.canBeTyped)
        #expect(CustomMetric(name: "Coffee", unit: "cups", kind: .typed(adds: true)).canBeTyped)
        #expect(!CustomMetric(name: "Sum", unit: "", kind: .formula([.metric("steps")])).canBeTyped)
    }

    @Test func remindersTurnIntoClockTimes() {
        #expect(Reminder(text: "Weigh in", time: 7 * 60 + 5).moments == [DateComponents(hour: 7, minute: 5)])
        // Monday is 1 here and 2 to Apple. Sunday is 7 here and 1 to Apple.
        #expect(Reminder(text: "Weigh in", time: 420, weekdays: [7, 1]).moments == [DateComponents(hour: 7, minute: 0, weekday: 2), DateComponents(hour: 7, minute: 0, weekday: 1)])
    }

    @Test func tagsUsedOnceAreOfferedAgain() {
        var document = UserDocument()
        document.notes = [Note(from: Day(2026, 1, 1), to: Day(2026, 1, 1), text: "", tags: ["Sauna", "Travel"], shownOn: nil)]
        #expect(document.tags == Note.firstTags + ["Sauna"])
    }

    @Test func aScoreCanBeTakenOffOneTab() {
        var document = UserDocument()
        let today = document.tabs[0].id
        document.removeScore(.readiness, from: today)
        #expect(!document.tab(today)!.cards.contains { $0.content == .score(.readiness) })
        #expect(document.tabs.contains { $0.cards.contains { $0.content == .score(.readiness) } })
        #expect(document.settings.readiness)
    }
}
