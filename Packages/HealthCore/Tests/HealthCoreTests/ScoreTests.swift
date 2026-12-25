import Foundation
import Testing
@testable import HealthCore

private struct Case: Decodable { var sex: String; var age, vo2, rhr, sleep: Double; var hrv: Double?; var fitness, pulse, sleepYears, variability, total, range: Double }
private let day = Day(2026, 6, 30)
/// The same value every day, ending on `day`.
private func flat(_ value: Double, _ days: Int, then changes: [Double?] = []) -> DailySeries {
    DailySeries(first: day - (days - 1), values: Array(repeating: value, count: days - changes.count) + changes)
}

@Suite struct HealthAgeTests {
    @Test func comparisonUsesTheSameTenthsAsTheAgeDifference() {
        var result = HealthAge.estimate(age: 42.96, sex: .male, fitness: 43, pulse: 60, sleepHours: nil, variability: nil)
        result.parts = [.init(input: .fitness, years: -0.26, value: 43, reference: 42)]
        #expect(result.comparison == "Estimated age 42.7 · Actual age 43.0")
        result.parts[0].years = 0.04
        #expect(result.comparison == "Estimated age 43.0 · Actual age 43.0")
    }

    @Test func matchesTheMethodCheckedInPhase1() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/health-age", withExtension: "json"))
        for c in try JSONDecoder().decode([Case].self, from: Data(contentsOf: url)) {
            let r = HealthAge.estimate(age: c.age, sex: c.sex == "M" ? .male : .female, fitness: c.vo2, pulse: c.rhr, sleepHours: c.sleep, variability: c.hrv)
            func years(_ k: HealthAge.Input) -> Double { r.parts.first { $0.input == k }?.years ?? 0 }
            #expect(abs(r.years - c.total) < 1e-9 && abs(r.margin - c.range) < 1e-9)
            #expect(abs(years(.fitness) - c.fitness) < 1e-9 && abs(years(.pulse) - c.pulse) < 1e-9)
            #expect(abs(years(.sleep) - c.sleepYears) < 1e-9 && abs(years(.variability) - c.variability) < 1e-9)
        }
    }

    private func inputs(vo2: DailySeries? = nil, pulse: DailySeries? = nil, sleep: DailySeries? = nil, hrv: DailySeries? = nil) -> HealthAge.Readings {
        HealthAge.Readings(fitness: vo2 ?? flat(42, 90), pulse: pulse ?? flat(60, 90), sleep: sleep ?? flat(430, 90), variability: hrv ?? flat(40, 90))
    }

    @Test func givesNoNumberWithoutTheEssentials() {
        let empty = DailySeries(first: day, values: [nil])
        #expect(HealthAge.on(day, born: Day(1984, 1, 1), sex: nil, inputs()) == .missing(["Sex, from Apple Health"]))
        #expect(HealthAge.on(day, born: nil, sex: .male, inputs(vo2: empty)) == .missing(["Date of birth, from Apple Health", "A cardio fitness reading from the last 90 days"]))
        #expect(HealthAge.on(day, born: Day(1984, 1, 1), sex: .male, inputs(pulse: flat(60, 13))) == .missing(["Resting heart rate on 1 more day"]))
    }

    @Test func leavesOutSleepAndHRVWhenThereIsTooLittle() throws {
        guard case .estimate(let r) = HealthAge.on(day, born: Day(1984, 1, 1), sex: .male, inputs(sleep: flat(430, 13), hrv: flat(40, 20))) else { Issue.record(); return }
        #expect(r.parts.map(\.input) == [.fitness, .pulse])
        #expect(r.confidence == .low)
        guard case .estimate(let full) = HealthAge.on(day, born: Day(1984, 1, 1), sex: .male, inputs()) else { Issue.record(); return }
        #expect(full.parts.map(\.input) == [.fitness, .pulse, .sleep, .variability] && full.confidence == .medium)
    }

    @Test func suggestsRealisticChangesLargestFirst() {
        let r = HealthAge.estimate(age: 45, sex: .male, fitness: 30, pulse: 76, sleepHours: 6, variability: 30)
        #expect(r.improvements.map(\.input) == [.fitness, .pulse, .sleep])
        #expect(r.improvements.allSatisfy { $0.years < 0 })
        #expect(HealthAge.estimate(age: 45, sex: .male, fitness: 70, pulse: 48, sleepHours: 7.5, variability: 30).improvements.isEmpty)
    }

    @Test func neverSuggestsAChangeThatRoundsToNothing() {
        // One beat above 60 would be worth 0.03 of a year, which is printed as 0.0.
        let r = HealthAge.estimate(age: 45, sex: .male, fitness: 30, pulse: 61, sleepHours: 6.95, variability: 30)
        #expect(r.improvements.map(\.input) == [.fitness])
    }

    @Test func historyHasOnePointEachMonday() {
        let history = HealthAge.history(through: day, weeks: 10, born: Day(1984, 1, 1), sex: .male, inputs(vo2: flat(42, 400), pulse: flat(60, 400)))
        #expect(history.count == 10 && history.allSatisfy { $0.day.weekday == 1 } && history.last!.day <= day)
    }
}

@Suite struct SleepScoreTests {
    private func score(asleep: Double = 450, awake: Double = 10, bed: Double = -60, wake: Double = 400, before: Int = 14, age: Int? = 42) -> SleepScore? {
        SleepScore.on(day, asleep: flat(450, 40, then: [asleep]), awake: flat(10, 40, then: [awake]),
                      bedtime: flat(-60, before + 1, then: [bed]), wakeTime: flat(400, before + 1, then: [wake]), age: age)
    }

    @Test func aGoodRegularNightScoresFullMarks() { #expect(score()?.total == 100) }

    @Test func eachPartLosesPointsInAStraightLine() throws {
        #expect(score(asleep: 384)?.parts.map(\.points) == [36, 35, 20])
        #expect(score(asleep: 240)?.parts[0].points == 0 && score(asleep: 600)?.parts[0].points == 30)
        #expect(score(bed: 15, wake: 475)?.parts[1].points == 17.5)
        #expect(score(awake: 27)?.parts[2].points == 18 && score(awake: 95)?.parts[2].points == 0)
    }

    @Test func olderPeopleHaveTheirOwnRange() { #expect(score(asleep: 540, age: 70)?.parts[0].points == 33.75) }

    @Test func needsSevenEarlierNights() {
        #expect(score(before: 6) == nil && score(before: 7) != nil)
        #expect(SleepScore.nightsNeeded(day, bedtime: flat(-60, 4)) == 4)
    }

    @Test func noNightNoScore() {
        #expect(SleepScore.on(day, asleep: flat(450, 40, then: [nil]), awake: flat(1, 40), bedtime: flat(1, 40), wakeTime: flat(1, 40), age: 42) == nil)
    }
}

@Suite struct ReadinessTests {
    private func ready(sleep: Double? = 100, pulse: Double? = 60, hrv: Double? = 45, load: [Double?] = [400, 400, 400]) -> Readiness? {
        Readiness.on(day, sleepScore: sleep, pulse: flat(60, 40, then: [pulse]), variability: flat(45, 40, then: [hrv]), activeEnergy: flat(400, 40, then: load + [50]))
    }

    @Test func anUsualDayScoresFullMarks() { #expect(ready()?.total == 100) }

    @Test func onlyTheUnhelpfulDirectionCosts() throws {
        #expect(ready(pulse: 50)?.total == 100 && ready(hrv: 80)?.total == 100 && ready(load: [100, 100, 100])?.total == 100)
        #expect(try #require(ready(pulse: 66)).total < 80)
        #expect(try #require(ready(hrv: 20)).total < 90)
        #expect(ready(sleep: 0)?.total == 65)
        #expect(ready(load: [900, 900, 900])?.total == 85)
    }

    @Test func todaysPartDayNeverCountsAsLoad() { #expect(ready(load: [400, 400, 400])?.parts.last?.points == 15) }

    @Test func sharesOutTheRestWhenAPartIsMissing() throws {
        let r = try #require(ready(sleep: 50, hrv: nil))
        #expect(r.parts.count == 3 && r.missing == [.variability])
        #expect(r.total == Int((100 * (17.5 + 30 + 15) / 80).rounded()))
        #expect(ready(sleep: nil) == nil && ready(pulse: nil) == nil)
    }

    @Test func needsFourteenEarlierDays() {
        #expect(Readiness.on(day, sleepScore: 90, pulse: flat(60, 14), variability: flat(45, 40), activeEnergy: flat(400, 40)) == nil)
    }
}

@Suite struct ScoreWordingTests {
    private let day = Day(2026, 6, 30)
    private func flat(_ value: Double, today: Double? = nil) -> DailySeries {
        DailySeries(first: day - 39, values: Array(repeating: value, count: 39) + [today ?? value])
    }
    @Test func sleepScoreNamesWhatCostTheMost() throws {
        let s = try #require(SleepScore.on(day, asleep: flat(450, today: 384), awake: flat(15), bedtime: flat(-60, today: -20), wakeTime: flat(400), age: 42))
        #expect(s.line.hasSuffix("Duration took the most off.") && s.shortLine.hasPrefix("Short sleep cost"))
        #expect(s.detail(s.parts[0]) == "6 h 24 min, full points from 7 h" && s.detail(s.parts[1]) == "Bedtime 40 min past your two-week usual")
    }
    @Test func readinessNamesWhatCostTheMost() throws {
        let r = try #require(Readiness.on(day, sleepScore: 95, pulse: flat(60, today: 68), variability: flat(42), activeEnergy: flat(500)))
        #expect(r.line.hasSuffix("A higher resting heart rate took the most off.") && r.shortLine == "Resting HR pulled it down")
        #expect(r.detail(r.parts[1]) == "68 bpm, usually 60" && r.detail(r.parts[3]) == "Close to your last 4 weeks")
    }
    @Test func handMeasuredReadingsUseTheWorstOfTheDay() {
        func d(_ m: Metric) -> DailySummary { DailySummary(metric: m.id, day: day, value: 5, low: 1, high: 9, count: 2) }
        #expect(UrgentAdvice.value(d(.systolic)) == 9 && UrgentAdvice.value(d(.bloodGlucose)) == 1 && UrgentAdvice.value(d(.bloodOxygen)) == 5)
    }
}
