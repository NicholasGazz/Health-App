import Foundation
import Testing
@testable import HealthCore

@Suite struct CatalogueTests {
    @Test func everyMetricHasItsOwnIDAndName() {
        #expect(Set(Metric.all.map(\.id)).count == Metric.all.count)
        #expect(Set(Metric.all.map(\.name)).count == Metric.all.count)
    }

    @Test func appleNamesMatchApplesDocumentation() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/apple-types", withExtension: "json"))
        let known = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: url))
        for metric in Metric.all {
            switch metric.apple {
            case .quantity(let name, _, _):
                let kind = name.split(separator: ":").first.map(String.init) ?? name
                #expect(known["cumulative"]!.contains(kind) || known["discrete"]!.contains(kind) || known["unstated"]!.contains(kind), "\(name)")
                if known["cumulative"]!.contains(kind) { #expect(metric.rule == .total, "\(name) adds up") }
                if known["discrete"]!.contains(kind) { #expect(metric.rule != .total, "\(name) does not add up") }
            case .category(let name, _): #expect(known["category"]!.contains(name), "\(name)")
            case .sleep: #expect({ if case .night = metric.rule { true } else { false } }())
            case nil: Issue.record("\(metric.name) has no Apple type")
            }
        }
    }

    @Test func coversEveryQuantityTypeOrSaysWhyNot() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/apple-types", withExtension: "json"))
        let known = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: url))
        let used = Set(Metric.all.compactMap { if case .quantity(let name, _, _) = $0.apple { name } else { nil } })
        let missing = Set(known["cumulative"]! + known["discrete"]! + known["unstated"]!).subtracting(used).subtracting(Metric.leftOut.keys)
        #expect(missing.isEmpty, "\(missing.sorted())")
        #expect(Metric.leftOut.values.allSatisfy { !$0.isEmpty })
    }

    @Test func aReadingThatSpansTheNightBelongsToTheMorning() {
        let days = Summariser().summaries(of: .wristTemperature, readings: [reading(.wristTemperature, 35.8, "2026-06-01 23:00", "2026-06-02 06:00")],
                                          zones: TimeZoneHistory(sydney))
        #expect(days.map(\.day) == [Day(2026, 6, 2)])
    }

    @Test func aReadingThatEndsAtMidnightBelongsToTheDayItCovers() {
        let days = Summariser().summaries(of: .restingHeartRate, readings: [reading(.restingHeartRate, 60, "2026-06-01 00:00", "2026-06-02 00:00")],
                                          zones: TimeZoneHistory(sydney))
        #expect(days.map(\.day) == [Day(2026, 6, 1)])
    }
}

@Suite struct AppleNameTests {
    @Test func identifiersMatchApples() {
        #expect(Metric.steps.apple?.identifier == "HKQuantityTypeIdentifierStepCount")
        #expect(Metric.cardioFitness.apple?.identifier == "HKQuantityTypeIdentifierVO2Max")
        #expect(Metric.byID["headache"]!.apple?.identifier == "HKCategoryTypeIdentifierHeadache")
    }
    @Test func entriesThatSayNothingHappenedAreNotCounted() {
        // Apple's values: severity 1 is "not present", appetite 1 is "no change", stand hour 1 is "idle", flow 5 is "none".
        #expect(AppleType.happened("headache", value: 2) && !AppleType.happened("headache", value: 1))
        #expect(!AppleType.happened("appetiteChanges", value: 1) && !AppleType.happened("appleStandHour", value: 1))
        #expect(!AppleType.happened("menstrualFlow", value: 5) && AppleType.happened("menstrualFlow", value: 1))
        #expect(AppleType.happened("mindfulSession", value: 0) && AppleType.happened("fainting", value: 0))
    }
}
