import Foundation
import Testing
@testable import HealthCore

let testMetric = Metric("test", "Test", .minutes, .average, .absolute(20))

/// Invented daily values with ordinary scatter, oldest first.
func scatter(_ days: Int, around level: Double = 420, spread: Double = 45, missing: Double = 0, seed: UInt64 = 1,
             plus change: (Int) -> Double = { _ in 0 }) -> [Double?] {
    var r = SeededRandom(seed), e = r.normal(0, spread)
    return (0..<days).map { i in
        e = 0.3 * e + r.normal(0, spread * (1 - 0.09).squareRoot())
        return r.fraction() < missing ? nil : level + e + change(i)
    }
}

let end = Day(2026, 12, 24)
func ending(_ values: [Double?]) -> DailySeries { DailySeries(first: end - (values.count - 1), values: values) }

@Suite struct ComparisonTests {
    let engine = TrendEngine(metric: testMetric)

    struct Case: Decodable {
        var period: Int, k: Double, smallest: Double, before: [Double?], now: [Double?], label: String, difference: Double?, z: Double?
    }

    @Test func matchesTheApprovedMethodExactly() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/phase1-comparisons", withExtension: "json"))
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: url))
        #expect(cases.count == 160)
        for c in cases {
            let metric = Metric("x", "X", .minutes, .average, .absolute(c.smallest))
            let result = TrendEngine(metric: metric, strictness: c.k).compare(c.now, with: c.before, period: c.period)
            switch result {
            case .notEnough: #expect(c.label == "not enough data")
            case .compared(let found):
                #expect((found.label?.rawValue ?? "steady") == c.label)
                #expect(abs(found.change - (try #require(c.difference))) < 1e-9)
                #expect(abs(found.certainty - (try #require(c.z))) < 1e-9)
            }
        }
    }

    @Test func saysHowManyMoreDaysAreNeeded() {
        let series = ending([1, 2, 3, 4])
        #expect(engine.compare(series, period: 3) == .notEnough(recorded: 4, needed: 6))
        #expect(engine.compare(series, period: 30) == .notEnough(recorded: 4, needed: 36))
    }

    @Test func missingDaysAreNotTreatedAsZero() throws {
        var values: [Double?] = Array(repeating: 400, count: 28)
        for i in [16, 19, 22] { values[i] = nil }
        guard case .compared(let c) = engine.compare(ending(values), period: 14) else { Issue.record("no result"); return }
        #expect(c.change == 0)
        #expect(c.label == nil)
    }

    @Test func oneWildDayDoesNotMakeATrend() {
        var values = scatter(60, spread: 10)
        values[50] = 2000
        guard case .compared(let c) = engine.compare(ending(values), period: 30) else { Issue.record("no result"); return }
        #expect(c.label == nil)
    }

    @Test func aRelativeSmallestChangeFollowsTheLevel() {
        #expect(SmallestChange.relative(0.005).size(from: 80) == 0.4)
    }

    @Test func seriesKeepsGaps() {
        let days = [DailySummary(metric: "m", day: end - 3, value: 1, low: 1, high: 1, count: 1),
                    DailySummary(metric: "m", day: end - 1, value: 2, low: 2, high: 2, count: 1)]
        let series = DailySeries(days, through: end)
        #expect(series.values == [1, nil, 2, nil])
        #expect(series.window(endingOn: end, days: 6) == [nil, nil, 1, nil, 2, nil])
        #expect(series.window(endingOn: end + 1, days: 2) == [nil, nil])
    }
}

@Suite struct FindingTests {
    let engine = TrendEngine(metric: testMetric)

    func kinds(_ values: [Double?], _ view: Int) -> [Finding.Kind] { engine.findings(ending(values), view: view).map(\.kind) }

    @Test func findsASuddenJump() throws {
        var values = scatter(40, spread: 15)
        values[39] = 700
        let jump = try #require(engine.findings(ending(values), view: 7).first { $0.kind == .jump })
        #expect(jump.label == .early)
        #expect(jump.change > 230)
        #expect(jump.days == end...end)
    }

    @Test func anOldJumpIsNotNews() {
        var values = scatter(40, spread: 15)
        values[34] = 700
        #expect(!kinds(values, 7).contains(.jump))
    }

    @Test func findsARunAcrossAMissingDay() {
        var values: [Double?] = scatter(30, spread: 15)
        values += [400, 408, nil, 415, 421, 433, 447, 460]
        #expect(kinds(values, 14).contains(.run(days: 7)))
    }

    @Test func aTinyRunIsIgnored() {
        #expect(!kinds(scatter(30, spread: 15) + [400, 401, 402, 403, 404, 405, 406], 14).contains { if case .run = $0 { true } else { false } })
    }

    @Test func findsDaysBecomingLessRegular() throws {
        let values = scatter(30, spread: 15, seed: 3) + scatter(30, spread: 80, seed: 4)
        let found = try #require(engine.findings(ending(values), view: 30).first { if case .moreVariable = $0.kind { true } else { false } })
        guard case .moreVariable(let times) = found.kind else { return }
        #expect(times > 2)
    }

    @Test func saysWhenTheLevelShifted() throws {
        let values = scatter(180, spread: 25, seed: 5) { $0 >= 120 ? 60 : 0 }
        let change = try #require(engine.findings(ending(values), view: 90).first { if case .change = $0.kind { true } else { false } })
        guard case .change(let shifted?) = change.kind else { Issue.record("no date"); return }
        #expect(abs(shifted.ordinal - (end - 59).ordinal) <= 4)
    }

    @Test func aWeeklySlopeIgnoresOneOddWeek() throws {
        var values: [Double?] = (0..<84).map { 400 + Double($0) }
        for i in 35..<42 { values[i] = 900 }
        let slope = try #require(engine.weekly(ending(values), days: 84).slope)
        #expect(abs(slope - 7) < 0.5)
    }

    @Test func weeklyAveragesSkipWeeksWithTooFewDays() {
        var values: [Double?] = Array(repeating: 400, count: 28)
        for i in 7..<12 { values[i] = nil }
        #expect(engine.weekly(ending(values), days: 28).averages == [400, nil, 400, 400])
    }

    @Test func findsSlowDriftOverAYear() {
        let values = scatter(365, seed: 6) { Double($0) * 0.2 }
        #expect(kinds(values, 365).contains { if case .drift = $0 { true } else { false } })
    }

    @Test func comparesWithTheSameTimeLastYear() throws {
        let values = scatter(460, seed: 7) { $0 > 365 ? 70 : 0 }
        let found = try #require(engine.findings(ending(values), view: 365).first { $0.kind == .sameTimeLastYear })
        #expect(abs(found.change - 70) < 20)
        #expect(found.comparedWith == (end - 453)...(end - 364))
    }

    @Test func seasonsNeedTwoYears() {
        func year(_ days: Int) -> [Double?] { scatter(days, seed: 8) { i in 40 * cos(2 * .pi * Double((end - (days - 1 - i)).ordinal - Day(2020, 7, 15).ordinal) / 365.25) } }
        #expect(!kinds(year(600), 365).contains { if case .season = $0 { true } else { false } })
        #expect(kinds(year(740), 365).contains(.season(highestMonth: 7)))
    }

    @Test func findsARecordWeek() throws {
        // The last full week is the lowest on record.
        let values = scatter(500, spread: 20, seed: 9) { $0 >= 490 ? -90 : 0 }
        let record = try #require(engine.findings(ending(values), view: 365).first { $0.kind == .lowestWeek })
        #expect(record.days.count == 7)
        #expect(record.days.lowerBound >= end - 13)
        #expect(record.label == nil)
    }

    @Test func aRecordNeedsAYearOfHistory() {
        #expect(!kinds(scatter(200, seed: 9), 180).contains(.lowestWeek))
    }

    @Test func todaysUnfinishedTotalIsLeftOut() {
        let steps = TrendEngine(metric: .steps)
        #expect(steps.lastUsableDay(today: end) == end - 1)
        #expect(engine.lastUsableDay(today: end) == end)
    }

    @Test func ranksStrongestFirstAndSpreadsAcrossMetrics() {
        func f(_ m: MetricID, _ label: Finding.Label?, _ size: Double, _ day: Day = end) -> Finding {
            Finding(metric: m, kind: .jump, label: label, change: size, size: size, days: day...day)
        }
        let ranked = Finding.ranked([f("a", .early, 9), f("a", .likely, 2), f("a", .likely, 3), f("b", .established, 1), f("c", .likely, 2.5), f("d", nil, 50)])
        #expect(ranked.map(\.metric) == ["b", "a", "c", "d", "a", "a"])
        #expect(ranked.map(\.size) == [1, 3, 2.5, 50, 2, 9])
        #expect(Finding.ranked([f("a", .early, 2, end - 5), f("b", .early, 2, end)]).map(\.metric) == ["b", "a"])
    }

    @Test func shortViewsNeverClaimAnEstablishedTrend() {
        for seed in 0..<40 {
            let values = scatter(60, spread: 10, seed: UInt64(seed)) { $0 >= 53 ? 200 : 0 }
            for view in [3, 7, 14] { #expect(!engine.findings(ending(values), view: view).contains { $0.label == .established }) }
        }
    }
}

@Suite struct LinkTests {
    func pair(_ days: Int, share: Double, seed: UInt64 = 1) -> (DailySeries, DailySeries) {
        let common = scatter(days, around: 0, spread: 1, seed: seed)
        let a = scatter(days, around: 0, spread: 1, seed: seed + 100), b = scatter(days, around: 0, spread: 1, seed: seed + 200)
        func mix(_ x: [Double?]) -> [Double?] { zip(common, x).map { $0! * share.squareRoot() + $1! * (1 - share).squareRoot() } }
        return (ending(mix(a)), ending(mix(b)))
    }

    @Test func findsMetricsThatMoveTogether() throws {
        let (a, b) = pair(180, share: 0.7)
        let link = try #require(MetricLink.between(a, b, days: 180))
        #expect(link.together)
        #expect(link.sharedDays == 180)
    }

    @Test func findsMetricsThatMoveInOppositeDirections() throws {
        let (a, b) = pair(180, share: 0.7)
        #expect(try #require(MetricLink.between(a, DailySeries(first: b.first, values: b.values.map { $0.map(-) }), days: 180)).together == false)
    }

    @Test func needsSixtySharedDays() {
        let (a, b) = pair(59, share: 0.95)
        #expect(MetricLink.between(a, b, days: 180) == nil)
    }

    @Test func twoMetricsThatBothDriftAreNotLinked() {
        let a = ending(scatter(365, seed: 21) { Double($0) }), b = ending(scatter(365, seed: 22) { Double($0) })
        #expect(MetricLink.between(a, b, days: 365) == nil)
    }
}

@Suite struct FalseAlarmTests {
    /// Guards the calibration. The full measurement is `swift run -c release trend-check`.
    @Test func rarelySpeaksWhenNothingChanged() {
        let engine = TrendEngine(metric: testMetric), runs = 400
        for view in [7, 14, 30, 90] {
            var early = 0, strong = 0
            for seed in 0..<runs {
                let found = engine.findings(ending(scatter(220, missing: 0.1, seed: UInt64(seed + 5000))), view: view)
                early += found.contains { $0.label == .early } ? 1 : 0
                strong += found.contains { ($0.label ?? .early) > .early } ? 1 : 0
            }
            #expect(Double(early) / Double(runs) < 0.12, "view \(view)")
            #expect(Double(strong) / Double(runs) < 0.03, "view \(view)")
        }
    }

    @Test func nitpickySaysMoreAndRelaxedSaysLess() {
        func count(_ s: Sensitivity) -> Int {
            (0..<200).reduce(0) { $0 + TrendEngine(metric: testMetric, sensitivity: s).findings(ending(scatter(60, seed: UInt64($1)) { $0 >= 46 ? 40 : 0 }), view: 14).count }
        }
        #expect(count(.nitpicky) > count(.standard))
        #expect(count(.standard) > count(.relaxed))
    }
}
