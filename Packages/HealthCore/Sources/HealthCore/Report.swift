import Foundation

/// Something to tell the owner when the app checks. It is never a medical alarm.
public struct HealthAlert: Hashable, Sendable, Identifiable {
    public var metric: MetricID
    public var title: String
    public var body: String
    public var urgent: UrgentAdvice?
    /// Stays the same while the same thing is going on, so it is only sent once.
    public var key: String
    public var id: String { key }

    static let nightsOutside = 5

    /// The series ends on today, or on yesterday for daily totals. `latest` adds the range within the newest day.
    public static func check(_ series: DailySeries, latest newest: DailySummary? = nil, metric: Metric, style: MetricStyle, person: Person, sensitivity: Sensitivity, today: Day,
                             name: String, format: ValueFormat, book: GuidelineBook = .standard) -> [HealthAlert] {
        var found: [HealthAlert] = []
        let recorded = series.values.enumerated().compactMap { i, v in v.map { (day: series.first + i, value: $0) } }
        guard let latest = recorded.last else { return [] }
        if latest.day >= today - 1, let advice = UrgentAdvice.check(metric.id, latest: newest.map(UrgentAdvice.value) ?? latest.value, recentDays: recorded.suffix(7).map(\.value)) {
            found.append(HealthAlert(metric: metric.id, title: advice.title, body: advice.steps.joined(separator: " "), urgent: advice,
                                     key: "\(metric.id.rawValue).urgent.\(latest.day.ordinal)"))
        }
        if style.alertOutsideGuideline == true {
            let run = recorded.reversed().prefix { book.assess(metric.id, $0.value, for: person).status.isOutside }
            if run.count >= nightsOutside, let first = run.last {
                let days = metric.isNightly ? "nights" : "days"
                found.append(HealthAlert(metric: metric.id, title: "\(name) has been outside the guideline",
                                         body: "Your last \(run.count) recorded \(days) were outside \(book.guideline(for: metric.id, person: person)?.shown ?? "the guideline").",
                                         key: "\(metric.id.rawValue).outside.\(first.day.ordinal)"))
            }
        }
        if style.alertOnTrend == true {
            let engine = TrendEngine(metric: metric, sensitivity: sensitivity)
            let trend = [14, 30, 90].lazy.flatMap { engine.findings(series, view: $0) }.first { ($0.label ?? .early) > .early }
            if let trend {
                let words = FindingText(trend, name: name, format: format)
                // One message a month for each direction.
                found.append(HealthAlert(metric: metric.id, title: words.sentence, body: words.detail,
                                         key: "\(metric.id.rawValue).trend.\(trend.change > 0 ? "up" : "down").\(today.parts.year)-\(today.parts.month)"))
            }
        }
        return found
    }
}

/// The last full week against the one before it.
public struct WeeklyReport: Hashable, Sendable {
    public struct Item: Sendable {
        public var metric: Metric, name: String, format: ValueFormat, series: DailySeries
        public init(metric: Metric, name: String, format: ValueFormat, series: DailySeries) {
            self.metric = metric; self.name = name; self.format = format; self.series = series
        }
    }
    public struct Line: Hashable, Sendable, Identifiable {
        public var id: MetricID
        public var name: String
        public var average: String
        /// Nil when the week before had too few days.
        public var change: String?
        public var recorded: String
        public var status: GuidelineStatus
    }
    public var week: ClosedRange<Day>
    public var lines: [Line]
    static let daysNeeded = 4

    public static func week(before today: Day, weekStart: Int) -> ClosedRange<Day> {
        let start = today.startOfWeek(on: weekStart) - 7
        return start...(start + 6)
    }

    public static func make(today: Day, weekStart: Int, _ items: [Item], person: Person, book: GuidelineBook = .standard) -> WeeklyReport {
        let week = week(before: today, weekStart: weekStart)
        return WeeklyReport(week: week, lines: items.compactMap { item in
            let now = item.series.window(endingOn: week.upperBound, days: 7).compactMap { $0 }
            let before = item.series.window(endingOn: week.lowerBound - 1, days: 7).compactMap { $0 }
            guard now.count >= daysNeeded else { return nil }
            func mean(_ v: [Double]) -> Double { v.reduce(0, +) / Double(v.count) }
            let night = item.metric.isNightly, per = item.metric.isClockTime ? "" : night ? " a night" : item.metric.rule == .total ? " a day" : ""
            return Line(id: item.metric.id, name: item.name, average: item.format.text(mean(now)) + per,
                        change: before.count >= daysNeeded ? item.format.change(mean(now) - mean(before)) : nil,
                        recorded: "\(now.count) of 7 \(night ? "nights" : "days")", status: book.assess(item.metric.id, mean(now), for: person).status)
        })
    }
}

public enum CSV {
    /// Quoted when needed. A leading = + - or @ would run as a formula in a spreadsheet, so text cells that start with one are marked as text.
    static func cell(_ text: String) -> String {
        let safe = "=+-@".contains(text.first ?? " ") ? "'" + text : text
        return safe.contains(where: { ",\"\r\n".contains($0) }) ? "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : safe
    }
    private static func number(_ value: Double) -> String {
        let r = (value * 1000).rounded() / 1000
        return r == r.rounded() && abs(r) < 1e15 ? String(Int(r)) : String(r)
    }
    public static func daily(_ metrics: [(name: String, format: ValueFormat, days: [DailySummary])]) -> String {
        var out = "Day,Metric,Value,Lowest,Highest,Readings,Unit\r\n"
        for (name, format, days) in metrics {
            // Clock times are easier to work with as text.
            func value(_ v: Double) -> String { format.metric.isClockTime ? cell(format.text(v)) : number(format.shown(v)) }
            let unit = format.metric.isClockTime ? "" : format.metric.unit == .minutes && format.unitName == "Hours and minutes" ? "min" : format.parts(0).unit
            for d in days {
                let p = d.day.parts, date = String(format: "%04d-%02d-%02d", p.year, p.month, p.day)
                out += [date, cell(name), value(d.value), value(d.low), value(d.high), String(d.count), cell(unit)].joined(separator: ",") + "\r\n"
            }
        }
        return out
    }
}

/// Round numbers for a chart's side axis.
public struct ChartAxis: Hashable, Sendable {
    public var low: Double
    public var high: Double
    public var marks: [Double]

    public init(low a: Double, high b: Double, durations: Bool = false) {
        var (lowest, highest) = (min(a, b), max(a, b))
        if highest - lowest < 1e-9 { lowest -= 1; highest += 1 }
        let range = highest - lowest
        var steps: [Double]
        if durations {
            steps = [5, 10, 15, 30, 60, 120, 180, 240, 360, 720, 1440]
        } else {
            let power = pow(10, (log10(range / 6)).rounded(.down))
            steps = [power, 2 * power, 5 * power, 10 * power, 20 * power]
        }
        let step = steps.first { (highest / $0).rounded(.up) - (lowest / $0).rounded(.down) <= 6 } ?? steps.last!
        let from = Int((lowest / step).rounded(.down)), to = Int((highest / step).rounded(.up))
        marks = (from...to).map { (Double($0) * step * 1e9).rounded() / 1e9 }
        low = marks.first!; high = marks.last!
    }
}
