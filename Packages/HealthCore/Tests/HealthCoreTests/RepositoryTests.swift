import Foundation
import Testing
@testable import HealthCore

/// A Health source the test controls, which also records what it was asked for.
actor TestSource: HealthSource {
    nonisolated let name = "Test"
    var all: [Reading] = []
    var segments: [SleepSegment] = []
    var pending: Changes?
    var asked: [DateInterval] = []
    var failNext = false
    struct Broken: Error {}

    var ownTotals: Double?
    func set(_ readings: [Reading]) { all = readings }
    func answerTotals(with value: Double) { ownTotals = value }
    func totals(of metric: Metric, days: ClosedRange<Day>, zones: TimeZoneHistory) async throws -> [DailySummary]? {
        ownTotals.map { value in days.map { DailySummary(metric: metric.id, day: $0, value: value, low: value, high: value, count: 1) } }
    }
    func set(_ sleep: [SleepSegment]) { segments = sleep }
    func next(_ changes: Changes) { pending = changes }
    func breakNext() { failNext = true }
    func forgetAsked() { asked = [] }

    func requestAccess(to metrics: [Metric]) async throws {}
    func firstRecord(of metric: Metric) async throws -> Date? { (all.map(\.start) + segments.map(\.start)).min() }
    func changes(to metric: Metric, since anchor: Data?) async throws -> Changes {
        guard anchor != nil else { return Changes(scope: .everything, anchor: Data([1])) }
        return pending ?? Changes(scope: .days([]), anchor: Data([2]))
    }
    func readings(of metric: Metric, in span: DateInterval) async throws -> [Reading] {
        asked.append(span)
        if failNext { failNext = false; throw Broken() }
        return all.filter { $0.metric == metric.id && $0.end >= span.start && $0.start <= span.end }
    }
    func sleep(in span: DateInterval) async throws -> [SleepSegment] {
        segments.filter { $0.end > span.start && $0.start < span.end }
    }
}

@Suite struct RepositoryTests {
    let source = TestSource(), store: any SummaryStore = MemoryStore()
    let today = Day(2026, 12, 25)
    var repository: HealthRepository { HealthRepository(source: source, store: store, zones: TimeZoneHistory(sydney)) }

    func weights(_ days: Int) -> [Reading] {
        (0..<days).map { i in
            let t = (today - i).start(in: sydney).addingTimeInterval(7 * 3600)
            return Reading(metric: Metric.weight.id, value: Double(80 + i % 3), start: t, end: t, source: watch)
        }
    }

    @Test func theFirstLoadReadsEverythingNewestFirst() async throws {
        await source.set(weights(400))
        try await repository.refresh(.weight, today: today)
        #expect(try await store.summaries(of: Metric.weight.id, in: (today - 500)...today).count == 400)
        let asked = await source.asked
        #expect(asked.count > 1)
        #expect(asked[0].start > asked[1].start)
    }

    @Test func laterLoadsReadOnlyTheDaysThatChanged() async throws {
        await source.set(weights(400))
        let repository = repository
        try await repository.refresh(.weight, today: today)
        await source.forgetAsked()
        var changed = weights(400)
        changed[10].value = 95
        await source.set(changed)
        await source.next(Changes(scope: .days([today - 10]), anchor: Data([2])))
        try await repository.refresh(.weight, today: today)
        #expect(await source.asked.count == 1)
        #expect(try await store.summaries(of: Metric.weight.id, in: (today - 10)...(today - 10)).map(\.value) == [95])
    }

    @Test func aReadingDeletedInAppleHealthDisappearsHereToo() async throws {
        await source.set(weights(5))
        let repository = repository
        try await repository.refresh(.weight, today: today)
        await source.set(weights(4))
        await source.next(Changes(scope: .days([today - 4]), anchor: Data([2])))
        try await repository.refresh(.weight, today: today)
        #expect(try await store.summaries(of: Metric.weight.id, in: (today - 10)...today).count == 4)
    }

    @Test func anInterruptedLoadIsRepeatedNotSkipped() async throws {
        await source.set(weights(400))
        await source.breakNext()
        let repository = repository
        await #expect(throws: TestSource.Broken.self) { try await repository.refresh(.weight, today: today) }
        #expect(try await store.anchor(for: Metric.weight.id) == nil)
        try await repository.refresh(.weight, today: today)
        #expect(try await store.summaries(of: Metric.weight.id, in: (today - 500)...today).count == 400)
    }

    @Test func aChangedNightAlsoUpdatesTheDaysBesideIt() async throws {
        await source.set([sleep(.asleep, "2026-12-23 23:00", "2026-12-24 06:00")])
        let repository = repository
        try await repository.refresh(.sleep, today: today)
        // The watch adds a late piece that moves the end of the sleep past midnight.
        await source.set([sleep(.asleep, "2026-12-23 23:00", "2026-12-24 06:00"), sleep(.asleep, "2026-12-24 21:00", "2026-12-24 23:30"),
                          sleep(.asleep, "2026-12-25 00:10", "2026-12-25 05:00")])
        await source.next(Changes(scope: .days([today - 1]), anchor: Data([2])))
        try await repository.refresh(.sleep, today: today)
        #expect(try await store.summaries(of: Metric.sleep.id, in: (today - 3)...today).map(\.value) == [420, 440])
    }

    @Test func aNightIsNotCutAtTheEdgeOfWhatWasLoaded() async throws {
        // A first load works in blocks. Every night crosses midnight, so every block edge cuts one.
        await source.set((0..<300).map { i -> SleepSegment in
            let end = (today - i).start(in: sydney).addingTimeInterval(6 * 3600)
            return SleepSegment(stage: .asleep, start: end.addingTimeInterval(-8 * 3600), end: end, source: watch)
        })
        try await repository.refresh(.sleep, today: today)
        let found = try await store.summaries(of: Metric.sleep.id, in: (today - 400)...today)
        #expect(found.count == 300)
        #expect(found.allSatisfy { $0.value == 480 })
    }

    @Test func correctingAReadingUpdatesThatDayAndUndoRestoresIt() async throws {
        let all = weights(5)
        await source.set(all)
        let repository = repository
        try await repository.refresh(.weight, today: today)
        let day = (today - 2)...(today - 2)
        try await repository.correct(all[2], of: .weight, to: .replace(70), reason: "Typing mistake", now: .now)
        #expect(try await store.summaries(of: Metric.weight.id, in: day).map(\.value) == [70])
        try await repository.undoCorrection(of: all[2], of: .weight)
        #expect(try await store.summaries(of: Metric.weight.id, in: day).map(\.value) == [82])
    }

    @Test func appleTotalsAreUsedExceptOnCorrectedDays() async throws {
        let walk = reading(.steps, 300, "2026-12-24 08:00", "2026-12-24 09:00")
        await source.set([walk])
        await source.answerTotals(with: 1234)
        let repository = repository
        try await repository.refresh(.steps, today: today)
        #expect(try await store.summaries(of: Metric.steps.id, in: (today - 1)...today).map(\.value) == [1234, 1234])
        try await repository.correct(walk, of: .steps, to: .replace(500), reason: "", now: .now)
        await source.next(Changes(scope: .days([today - 1, today]), anchor: Data([3])))
        try await repository.refresh(.steps, today: today)
        #expect(try await store.summaries(of: Metric.steps.id, in: (today - 1)...today).map(\.value) == [500, 1234])
    }

    @Test func reportsProgressUpToComplete() async throws {
        await source.set(weights(400))
        let seen = Progress()
        try await repository.refresh(.weight, today: today) { await seen.add($0) }
        let all = await seen.all
        #expect(all == all.sorted())
        #expect(all.last == 1)
    }
    actor Progress { var all: [Double] = []; func add(_ x: Double) { all.append(x) } }
}

@Suite struct SampleSourceTests {
    let source = SampleSource(today: Day(2026, 12, 25), zone: sydney, years: 3)

    @Test func givesTheSameDataEveryTime() async throws {
        let span = DateInterval(start: at("2026-11-01 00:00"), end: at("2026-12-01 00:00"))
        for metric in Metric.all {
            #expect(try await source.readings(of: metric, in: span).map(\.value) == source.readings(of: metric, in: span).map(\.value))
        }
    }

    @Test func fillsEveryMetricWithBelievableNumbers() async throws {
        let believable: [MetricID: ClosedRange<Double>] = [
            "sleep": 200...620, "bedtime": -200...200, "wakeTime": 250...660, "timeAwake": 0...150, "restingHeartRate": 45...80,
            "walkingHeartRate": 70...130, "overnightHRV": 15...110, "respiratoryRate": 11...19, "cardioFitness": 35...50, "weight": 70...90,
            "bodyFat": 12...28, "waist": 78...95, "steps": 300...25_000, "distance": 0.2...20, "activeEnergy": 50...1500, "exercise": 0...180]
        let store: any SummaryStore = MemoryStore(), repository = HealthRepository(source: source, store: store, zones: TimeZoneHistory(sydney))
        for metric in Metric.all where believable[metric.id] != nil {
            try await repository.refresh(metric, today: source.today)
            let days = try await store.summaries(of: metric.id, in: (source.today - 1100)...source.today)
            #expect(days.count > 20, "\(metric.name) has \(days.count) days")
            let range = try #require(believable[metric.id])
            #expect(days.allSatisfy { range.contains($0.value) }, "\(metric.name): \(days.map(\.value).min() ?? 0) to \(days.map(\.value).max() ?? 0)")
        }
    }

    @Test func leavesSomeDaysMissing() async throws {
        let store: any SummaryStore = MemoryStore(), repository = HealthRepository(source: source, store: store, zones: TimeZoneHistory(sydney))
        try await repository.refresh(.sleep, today: source.today)
        let count = try await store.summaries(of: Metric.sleep.id, in: (source.today - 364)...source.today).count
        #expect((300...360).contains(count))
    }
}
