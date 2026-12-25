import Foundation
import Testing
@testable import HealthCore

struct WorkoutEffortTests {
    private let start = Date(timeIntervalSince1970: 1_780_000_000)
    private func beats(_ values: [(minute: Double, bpm: Double)]) -> [Reading] {
        values.map { let at = start.addingTimeInterval($0.minute * 60); return Reading(metric: Metric.heartRate.id, value: $0.bpm, start: at, end: at, source: Source(id: "w", name: "Watch", kind: .watch)) }
    }

    /// At 40, the estimated maximum is 180, so moderate is 90 to 126.
    @Test func sharesTheWorkoutBetweenPublishedBands() throws {
        let readings = beats([(0, 80), (1, 90), (2, 126), (3, 127), (4, 150)])
        let effort = try #require(WorkoutEffort(readings, from: start, to: start.addingTimeInterval(300), age: 40))
        #expect(effort.maximum == 180)
        #expect(effort.minutes == [.below: 1, .moderate: 2, .above: 2])
    }

    @Test func gapsAreNotFilledIn() throws {
        let readings = beats([(0, 100), (20, 100)])
        let effort = try #require(WorkoutEffort(readings, from: start, to: start.addingTimeInterval(30 * 60), age: 40))
        // Each reading stands for at most two minutes.
        #expect(effort.minutes == [.moderate: 4])
    }

    @Test func needsAnAgeAndReadingsDuringTheWorkout() {
        #expect(WorkoutEffort(beats([(0, 100)]), from: start, to: start.addingTimeInterval(300), age: nil) == nil)
        #expect(WorkoutEffort(beats([(-10, 100), (9, 100)]), from: start, to: start.addingTimeInterval(300), age: 40) == nil)
    }
}

struct CycleEstimateTests {
    private let first = Day(2026, 1, 1)
    /// Five days of bleeding at the start of each cycle.
    private func bleeding(_ starts: [Int]) -> [Day] { starts.flatMap { s in (0..<5).map { first + s + $0 } } }

    @Test func usesTheTypicalLengthOfEarlierCycles() {
        let found = CycleEstimate.from(bleeding([0, 28, 57, 85]), today: first + 90)
        #expect(found == .next((first + 111)...(first + 115), typical: 28, cycles: 3))
    }

    @Test func aMissedDayDoesNotStartANewPeriod() {
        let days = [0, 1, 3, 4, 28, 29, 31, 56, 57, 84].map { first + $0 }
        #expect(CycleEstimate.from(days, today: first + 85) == .next((first + 110)...(first + 114), typical: 28, cycles: 3))
    }

    @Test func saysHowManyMoreCyclesItNeeds() {
        #expect(CycleEstimate.from([], today: first) == .needs(3))
        #expect(CycleEstimate.from(bleeding([0, 28]), today: first + 30) == .needs(2))
    }

    /// Outside 21 to 35 days, or very uneven, a guess would mislead.
    @Test func doesNotGuessWhenCyclesVaryTooMuch() {
        #expect(CycleEstimate.from(bleeding([0, 24, 60, 84]), today: first + 90) == .tooVaried)
        #expect(CycleEstimate.from(bleeding([0, 45, 90, 135]), today: first + 140) == .tooVaried)
    }

    @Test func anOldLogIsNotStretchedForward() {
        #expect(CycleEstimate.from(bleeding([0, 28, 56, 84]), today: first + 200) == .needs(3))
    }
}

struct PrintedRangeTests {
    @Test func keepsTheRangePrintedOnALabResult() throws {
        let made = CustomMetric(name: "Ferritin", unit: "µg/L", kind: .typed(adds: false), printedRange: "30 to 300")
        #expect(try JSONDecoder().decode(CustomMetric.self, from: JSONEncoder().encode(made)).printedRange == "30 to 300")
    }
    @Test func readsMetricsSavedBeforeRangesExisted() throws {
        var old = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(CustomMetric(name: "Coffee", unit: "cups", kind: .typed(adds: true)))) as? [String: Any])
        old["printedRange"] = nil
        #expect(try JSONDecoder().decode(CustomMetric.self, from: JSONSerialization.data(withJSONObject: old)).name == "Coffee")
    }
}
