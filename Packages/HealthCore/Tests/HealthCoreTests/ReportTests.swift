import Foundation
import Testing
@testable import HealthCore

private let today = Day(2026, 12, 25), man = Person(age: 42, sex: .male)
private func series(_ values: [Double?]) -> DailySeries { DailySeries(first: today - (values.count - 1), values: values) }

@Suite struct ExplanationTests {
    @Test func everyMetricHasCompleteContent() {
        for metric in Metric.all {
            guard let e = Explanation.of(metric.id) else { Issue.record("\(metric.name) has none"); continue }
            #expect(![e.what, e.how, e.doctor].contains("") && !e.lower.isEmpty && !e.higher.isEmpty && !e.act.isEmpty)
            let all = ([e.what, e.how, e.doctor] + e.lower + e.higher + e.act).joined(separator: " ")
            #expect(!all.contains("—") && !all.contains("911"), "\(metric.name)")
        }
        #expect(Set(Explanation.all.keys) == Set(Metric.all.map(\.id)))
    }

    private func meaning(_ metric: Metric, _ values: [Double?]) -> String {
        Meaning.of(series(values), metric: metric, person: man, format: ValueFormat(metric)).text
    }

    @Test func saysHowFarOutsideTheGuidelineAndHowOften() {
        #expect(meaning(.sleep, Array(repeating: 450, count: 13) + [384]) == "Last night was 36 min under the guideline. One reading like this is common, so see whether it continues.")
        #expect(meaning(.sleep, Array(repeating: 390, count: 14)) == "Last night was 30 min under the guideline. So were 14 of your last 14 recorded nights, which matters more than any single night.")
        #expect(meaning(.systolic, [152]) == "Your latest reading was 12 mmHg over the guideline. Check it again, and see whether it stays there, before drawing conclusions.")
        #expect(meaning(.restingHeartRate, Array(repeating: 63, count: 9)) == "Your latest reading is within the guideline, and so were all 9 of your last recorded days.")
    }

    @Test func withoutAGuidelineItGivesTheReasonAndYourTypicalValue() {
        #expect(meaning(.overnightHRV, Array(repeating: 44, count: 20) + [41]) == "No health body has agreed on a range. HRV varies widely between healthy people. Your typical value over the last 30 days is 44 ms.")
    }

    @Test func missingDataIsNeverZero() { #expect(meaning(.sleep, [nil]) == "No data available, or access is off.") }
}

@Suite struct AlertTests {
    private func alerts(_ values: [Double?], _ metric: Metric = .sleep, trend: Bool = true, outside: Bool = true) -> [HealthAlert] {
        HealthAlert.check(series(values), metric: metric, style: MetricStyle(alertOnTrend: trend, alertOutsideGuideline: outside), person: man,
                          sensitivity: .standard, today: today, name: metric.name, format: ValueFormat(metric))
    }
    @Test func fiveOutsideInARow() {
        #expect(alerts(Array(repeating: 450, count: 60) + Array(repeating: 380, count: 5), trend: false).map(\.title) == ["Sleep has been outside the guideline"])
        #expect(alerts(Array(repeating: 450, count: 60) + Array(repeating: 380, count: 4), trend: false).isEmpty)
    }
    @Test func likelyChangesOnly() {
        #expect(alerts(scatter(60, around: 450, spread: 20, seed: 4) { $0 >= 46 ? -120 : 0 }, outside: false).count == 1)
        #expect(alerts(scatter(60, around: 450, spread: 20, seed: 4), outside: false).isEmpty)
    }
    @Test func urgentReadingsAlwaysComeFirst() {
        #expect(alerts([88], .bloodOxygen, trend: false, outside: false).first?.urgent?.level == .urgent)
    }
    @Test func theSameAlertIsNotRepeated() {
        func next(_ days: Int) -> String {
            let s = DailySeries(first: today, values: Array(repeating: 380, count: days))
            return HealthAlert.check(s, metric: .sleep, style: MetricStyle(alertOutsideGuideline: true), person: man, sensitivity: .standard, today: s.last, name: "Sleep", format: ValueFormat(.sleep))[0].key
        }
        #expect(next(6) == next(7))
    }
}

@Suite struct WeeklyReportTests {
    @Test func comparesTheLastFullWeekWithTheOneBefore() throws {
        // 25 December 2026 is a Friday, so the last full week is Monday 14 to Sunday 20 December.
        let s = DailySeries(first: Day(2026, 12, 7), values: Array(repeating: 420, count: 7) + Array(repeating: 450, count: 7) + [10, 10])
        let r = WeeklyReport.make(today: today, weekStart: 1, [.init(metric: .sleep, name: "Sleep", format: ValueFormat(.sleep), series: s)], person: man)
        #expect(r.week == Day(2026, 12, 14)...Day(2026, 12, 20))
        let line = try #require(r.lines.first)
        #expect(line.average == "7 h 30 min a night" && line.change == "+30 min" && line.recorded == "7 of 7 nights" && line.status == .within)
    }
    @Test func leavesOutMetricsWithTooFewDays() {
        let s = DailySeries(first: Day(2026, 12, 14), values: [420, 420, 420, nil, nil, nil, nil])
        #expect(WeeklyReport.make(today: today, weekStart: 1, [.init(metric: .sleep, name: "Sleep", format: ValueFormat(.sleep), series: s)], person: man).lines.isEmpty)
    }
}

@Suite struct ExportTests {
    @Test func writesASpreadsheetFileThatCannotRunFormulas() {
        let s = [DailySummary(metric: Metric.weight.id, day: Day(2026, 5, 1), value: 80.05, low: 80, high: 80.1, count: 2)]
        #expect(CSV.daily([("Weight, morning", ValueFormat(.weight), s)]) == "Day,Metric,Value,Lowest,Highest,Readings,Unit\r\n2026-05-01,\"Weight, morning\",80.05,80,80.1,2,kg\r\n")
        #expect(CSV.cell("=1+1") == "'=1+1" && CSV.cell("a \"b\"") == "\"a \"\"b\"\"\"")
    }
}

@Suite struct AxisTests {
    @Test(arguments: [(57.0, 68.0, 56.0, 68.0), (0, 11800, 0, 12000), (77.4, 79.1, 77, 79.5), (5, 5, 4, 6)])
    func roundEndsAroundTheData(_ low: Double, _ high: Double, _ from: Double, _ to: Double) {
        let axis = ChartAxis(low: low, high: high)
        #expect(axis.low == from && axis.high == to, "\(axis)")
        #expect((3...7).contains(axis.marks.count))
    }
    @Test func hoursAreWholeForDurations() {
        let axis = ChartAxis(low: 290, high: 560, durations: true)
        #expect(axis.marks == [240, 300, 360, 420, 480, 540, 600] || axis.marks == [240, 360, 480, 600])
    }
}
