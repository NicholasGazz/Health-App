import Foundation
import Testing
@testable import HealthCore

@Suite struct PlotTests {
    private let end = Day(2026, 6, 30)
    private func series(_ count: Int, _ value: (Int) -> Double?) -> DailySeries {
        DailySeries(first: end - (count - 1), values: (0..<count).map(value))
    }

    @Test func aMonthHasOnePointADay() {
        let p = MetricPlot(series(400) { Double($0) }, metric: .restingHeartRate, timeframe: .month, end: end, band: nil)
        #expect(p.points.count == 30 && p.days == (end - 29)...end && p.points.last?.value == 399)
    }

    @Test func chosenDatesReplaceTheTimeframe() {
        let p = MetricPlot(series(400) { Double($0) }, metric: .restingHeartRate, timeframe: .year, end: end, from: end - 44, band: nil)
        #expect(p.days == (end - 44)...end && p.points.count == 45 && p.before.isEmpty)
        #expect(p.labels.count == 4)
    }

    @Test func aYearHasOnePointAWeekAndTheYearBefore() {
        let p = MetricPlot(series(800) { _ in 60 }, metric: .restingHeartRate, timeframe: .year, end: end, band: nil)
        #expect(p.points.count == 53 && p.points.last!.days.upperBound == end)
        #expect(p.before.compactMap(\.value).count >= 52)
        // The year before lines up with this year.
        #expect(p.before[0].day == p.points[0].day)
    }

    @Test func everythingStartsAtTheFirstReading() {
        #expect(MetricPlot(series(200) { _ in 1 }, metric: .weight, timeframe: .all, end: end, band: nil).days.lowerBound == end - 199)
        // Ten years are drawn as months.
        let long = MetricPlot(series(3650) { _ in 1 }, metric: .weight, timeframe: .all, end: end, band: nil)
        #expect((100...130).contains(long.points.count))
    }

    @Test func gapsAreStretchesWithNoReadings() {
        let p = MetricPlot(series(30) { (10...12).contains($0) ? nil : 60 }, metric: .restingHeartRate, timeframe: .month, end: end, band: nil)
        #expect(p.gaps == [(end - 19)...(end - 17)])
        #expect(p.runs.map(\.count) == [10, 17])
        #expect(p.usual == 60 && p.recorded == 27)
    }

    @Test func theScaleShowsANearbyGuidelineButNotADistantOne() {
        let near = MetricPlot(series(30) { _ in 400 }, metric: .sleep, timeframe: .month, end: end, band: GuidelineBand(low: 420, high: 540))
        #expect(near.axis.low <= 400 && near.axis.high >= 540)
        let far = MetricPlot(series(30) { 58 + Double($0 % 5) }, metric: .restingHeartRate, timeframe: .month, end: end, band: GuidelineBand(low: 60, high: 100))
        #expect(far.axis.high < 90)
    }

    @Test func axisMarksAreRoundInTheUnitShown() {
        let pounds = ValueFormat(.weight, unit: "lb")
        let p = MetricPlot(series(30) { 78 + Double($0 % 3) }, metric: .weight, timeframe: .month, end: end, band: nil, format: pounds)
        #expect(p.axis.marks.map(pounds.axis).allSatisfy { !$0.contains(".") })
        #expect(p.axis.low <= 78 && p.axis.high >= 80)
    }

    @Test func totalsStartAtZero() {
        #expect(MetricPlot(series(30) { _ in 9000 }, metric: .steps, timeframe: .month, end: end, band: nil).axis.low == 0)
    }

    @Test func periodsStepBackAndStopAtToday() {
        #expect(Timeframe.week.moved(end, by: -1, today: end, first: end - 100) == end - 7)
        #expect(Timeframe.week.moved(end - 3, by: 1, today: end, first: end - 100) == end)
        #expect(Timeframe.week.canMove(end, by: 1, today: end, first: end - 100) == false)
        #expect(Timeframe.week.canMove(end - 98, by: -1, today: end, first: end - 100) == false)
        #expect(Timeframe.all.canMove(end, by: -1, today: end, first: end - 100) == false)
    }

    @Test func labelsAreSpreadAcross() {
        let week = MetricPlot(series(30) { _ in 1 }, metric: .weight, timeframe: .week, end: end, band: nil)
        #expect(week.labels.map(\.text) == ["Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue"])
        let month = MetricPlot(series(30) { _ in 1 }, metric: .weight, timeframe: .month, end: end, band: nil)
        #expect(month.labels.count == 4 && month.labels.first?.text == "1 Jun" && month.labels.last?.text == "30 Jun")
        let year = MetricPlot(series(800) { _ in 1 }, metric: .weight, timeframe: .year, end: end, band: nil)
        #expect(year.labels.count == 4 && year.labels.last?.text == "Jun 26")
    }

    @Test func aPeriodIsDescribedForVoiceOver() {
        let p = MetricPlot(series(60) { $0 < 30 ? 60 : 70 }, metric: .restingHeartRate, timeframe: .month, end: end, band: nil)
        #expect(p.spoken(name: "Resting heart rate", format: ValueFormat(.restingHeartRate), guideline: "60 to 100 bpm")
            == "Resting heart rate, 1 Jun to 30 Jun. 30 of 30 days recorded. Usually 70 bpm, from 70 bpm to 70 bpm. Guideline 60 to 100 bpm.")
    }
}

@Suite struct CardRowTests {
    @Test func halvesPairUpAndWideCardsStandAlone() {
        let half = { Card(.metric(Metric.steps.id)) }, full = Card(.whatChanged, .number, .full)
        let cards = [half(), full, half(), half(), half()]
        #expect(Card.rows(cards).map(\.count) == [1, 1, 2, 1])
        #expect(Card.rows(cards).flatMap { $0 } == cards)
        #expect(Card.rows(cards, single: true).map(\.count) == [1, 1, 1, 1, 1])
    }
    @Test func theTemplatesHaveEveryApprovedCard() {
        let contents = Set(TabPage.templates.flatMap { $0.tab.cards.map(\.content) })
        #expect(contents.contains(.heartNotices) && contents.contains(.strength) && contents.contains(.workouts))
    }
}

@Suite struct StorageTests {
    @Test func aYearOfSummariesIsStoredCompactly() throws {
        let days = (0..<365).map { DailySummary(metric: Metric.weight.id, day: Day(2026, 1, 1) + $0, value: 78.25, low: 78, high: 79, count: 2) }
        let data = SummaryBlock.encode(days)
        #expect(data.count < 13_000)
        #expect(SummaryBlock.decode(data, metric: Metric.weight.id) == days)
        #expect(SummaryBlock.decode(Data([1, 2, 3]), metric: Metric.weight.id).isEmpty)
    }

    @Test func removedReadingsMeanOneFullCheckAWeek() throws {
        let start = at("2026-06-01 08:00"), week = 7 * 86_400.0, recent = Set((0..<SyncState.recentDays).map { Day(2026, 6, 2) - $0 })
        var state = SyncState(anchor: Data([1]), fullOn: start)
        #expect(state.scope(changed: [Day(2020, 1, 1)], removed: false, now: start + 60, today: Day(2026, 6, 2)) == .days([Day(2020, 1, 1)]))
        // Apple does not say which day a removed reading was on, so recent days are checked now and the rest later.
        #expect(state.scope(changed: [], removed: true, now: start + 120, today: Day(2026, 6, 2)) == .days(recent))
        #expect(state.scope(changed: [], removed: false, now: start + 180, today: Day(2026, 6, 2)) == .days([]))
        #expect(state.scope(changed: [], removed: false, now: start + week, today: Day(2026, 6, 8)) == .everything)
        #expect(state.scope(changed: [], removed: false, now: start + 2 * week, today: Day(2026, 6, 15)) == .days([]))
        #expect(try SyncState.read(state.data()) == state)
    }
}
