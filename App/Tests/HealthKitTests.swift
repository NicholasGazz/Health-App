@testable import AppleHealth
import HealthCore
import HealthKit
import XCTest

/// What can only be checked with Apple's frameworks. A wrong name or unit in HealthKit stops an app, so every one is tried here.
final class HealthKitTests: XCTestCase {
    func testEveryMetricHasATypeAndAUnitThatFits() {
        for metric in Metric.all where metric.apple != nil {
            guard let type = HealthKitSource.sampleType(metric) else { print("Not on this iOS version: \(metric.name)"); continue }
            guard let quantity = type as? HKQuantityType else { continue }
            guard let (unit, _) = HealthKitSource.unit(metric) else { XCTFail("No unit for \(metric.name)"); continue }
            XCTAssertTrue(quantity.is(compatibleWith: unit), "\(metric.name) cannot be read in \(unit)")
        }
    }

    func testDailyRuleSuitsEachType() {
        for metric in Metric.all {
            guard let type = HealthKitSource.sampleType(metric) as? HKQuantityType, metric.rule == .total else { continue }
            XCTAssertEqual(type.aggregationStyle, .cumulative, "\(metric.name) cannot be added up")
        }
    }

    /// Without permission these fail or come back empty. What matters is that none of them stops the app.
    func testEveryMetricCanBeAskedFor() async throws {
        let source = HealthKitSource(), today = Day(.now, in: .current)
        for metric in Metric.all where metric.apple != nil {
            _ = try? await source.totals(of: metric, days: (today - 3)...today, zones: TimeZoneHistory(.current))
            _ = try? await source.readings(of: metric, in: DateInterval(start: .now.addingTimeInterval(-86_400), end: .now))
            _ = try? await source.firstRecord(of: metric)
        }
        for kind in RecordKind.allCases { _ = try? await source.records(kind, in: DateInterval(start: .now.addingTimeInterval(-86_400), end: .now)) }
    }

    /// Apple stops an app that asks to save a type it keeps for itself, before the permission sheet appears.
    func testAskingForAccessIsAllowed() async throws {
        let store = HKHealthStore(), source = HealthKitSource()
        let saves = Set(Metric.all.filter { source.canSave($0) }.compactMap(HealthKitSource.sampleType))
        XCTAssertGreaterThan(saves.count, 5)
        Task { try? await store.requestAuthorization(toShare: saves, read: []) }
        Task { try? await source.requestAccess(to: Metric.all) }
        for kind in RecordKind.allCases { Task { try? await source.requestRecords(kind) } }
        try await Task.sleep(for: .seconds(8))
    }
}

final class StoreTests: XCTestCase {
    private var file: URL!
    override func setUp() { file = .temporaryDirectory.appending(path: "\(UUID()).store") }

    func testSummariesAnchorsAndCorrectionsAreKept() async throws {
        let first = Day(2025, 12, 28), id = Metric.steps.id
        let days = (0..<10).map { DailySummary(metric: id, day: first + $0, value: Double($0), low: 0, high: 9, count: 1) }
        let store = try SwiftDataStore.open(at: file)
        try await store.replace(id, days: first...(first + 9), with: days)
        try await store.replace(id, days: (first + 3)...(first + 4), with: [])
        try await store.setAnchor(Data([1]), for: id)
        try await store.setAnchor(Data([2]), for: id)
        let correction = Correction(reading: UUID(), metric: id, change: .leaveOut, reason: "Test", madeOn: .now)
        try await store.save(correction)

        let again = try SwiftDataStore.open(at: file)
        let kept = try await again.summaries(of: id, in: first...(first + 9)), anchor = try await again.anchor(for: id), corrections = try await again.corrections(for: id)
        XCTAssertEqual(kept.map(\.value), [0, 1, 2, 5, 6, 7, 8, 9])
        XCTAssertEqual(anchor, Data([2]))
        XCTAssertEqual(corrections.map(\.reading), [correction.reading])
        try await again.removeCorrection(of: correction.reading)
        let left = try await again.corrections(for: id)
        XCTAssertTrue(left.isEmpty)
    }

    func testTenYearsOfOneMetricLoadsQuickly() async throws {
        let id = Metric.steps.id, first = Day(2016, 1, 1), store = try SwiftDataStore.open(at: file)
        try await store.replace(id, days: first...(first + 3651), with: (0..<3652).map { DailySummary(metric: id, day: first + $0, value: Double($0), low: 0, high: 1, count: 1) })
        let start = ContinuousClock.now
        let found = try await store.summaries(of: id, in: first...(first + 3651))
        XCTAssertEqual(found.count, 3652)
        XCTAssertLessThan(ContinuousClock.now - start, .milliseconds(200))
    }
}
