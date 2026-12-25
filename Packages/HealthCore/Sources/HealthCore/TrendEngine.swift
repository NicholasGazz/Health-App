import Foundation

/// How readily small changes are mentioned.
public enum Sensitivity: String, Codable, Sendable, CaseIterable {
    case relaxed, standard, nitpicky
    public var strictness: Double {
        switch self {
        case .relaxed: 1.3
        case .standard: 1
        case .nitpicky: 0.75
        }
    }
}

/// Something worth saying about how a metric changed. It never says whether the change is healthy.
public struct Finding: Hashable, Sendable {
    public enum Label: String, Codable, Sendable, Comparable {
        case early, likely, established
        private var order: Int { self == .early ? 0 : self == .likely ? 1 : 2 }
        public static func < (a: Label, b: Label) -> Bool { a.order < b.order }
    }
    public enum Kind: Hashable, Sendable {
        /// This period against the one before, with the date it shifted when that is clear.
        case change(shifted: Day?)
        case jump
        case run(days: Int)
        /// Day-to-day spread, as a multiple of what it was.
        case moreVariable(times: Double)
        case drift(perWeek: Double)
        case sameTimeLastYear
        case season(highestMonth: Int)
        case lowestWeek, highestWeek
    }
    public var metric: MetricID
    public var kind: Kind
    /// Nil for records, which are facts rather than trends.
    public var label: Label?
    public var change: Double
    /// Change as a multiple of the metric's smallest meaningful change.
    public var size: Double
    public var days: ClosedRange<Day>
    public var comparedWith: ClosedRange<Day>?

    public init(metric: MetricID, kind: Kind, label: Label?, change: Double, size: Double, days: ClosedRange<Day>, comparedWith: ClosedRange<Day>? = nil) {
        self.metric = metric; self.kind = kind; self.label = label; self.change = change; self.size = size
        self.days = days; self.comparedWith = comparedWith
    }

    /// Strongest label, then largest, then most recent. Every metric gets a turn before one repeats.
    public static func ranked(_ findings: [Finding]) -> [Finding] {
        let sorted = findings.sorted { a, b in
            let x = a.label.map { $0 == .early ? 1 : $0 == .likely ? 2 : 3 } ?? 0, y = b.label.map { $0 == .early ? 1 : $0 == .likely ? 2 : 3 } ?? 0
            return (x, a.size, a.days.upperBound) > (y, b.size, b.days.upperBound)
        }
        var turn: [MetricID: Int] = [:]
        return sorted.enumerated().map { index, finding in
            defer { turn[finding.metric, default: 0] += 1 }
            return (turn[finding.metric, default: 0], index, finding)
        }.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map(\.2)
    }
}

public struct Comparison: Hashable, Sendable {
    public var label: Finding.Label?
    public var change: Double
    public var size: Double
    /// Change against ordinary day-to-day scatter.
    public var certainty: Double
}

public enum ComparisonResult: Hashable, Sendable {
    case notEnough(recorded: Int, needed: Int)
    case compared(Comparison)
}

/// The rules in docs/phase1/methods.md, section 4.
public struct TrendEngine: Sendable {
    public var metric: Metric
    public var strictness: Double

    public init(metric: Metric, strictness: Double = 1) { self.metric = metric; self.strictness = strictness }
    public init(metric: Metric, sensitivity: Sensitivity) { self.init(metric: metric, strictness: sensitivity.strictness) }

    public static let periods = [3, 7, 14, 30, 90, 180, 365]
    /// The longest of these that fits in so many days.
    public static func view(fitting days: Int) -> Int { periods.last { $0 <= days } ?? periods[0] }

    /// Recorded days needed in each of the two periods.
    static let cover = [3: 3, 7: 5, 14: 9, 30: 18, 90: 54, 180: 108, 365: 219]

    /// Certainty needed for each label, set by running thousands of invented series in which nothing
    /// changed (`swift run -c release trend-check`).
    static let cuts: [Int: (early: Double, likely: Double, established: Double)] = [
        3: (3.9, .infinity, .infinity), 7: (3.5, 5.9, .infinity), 14: (3.0, 4.5, .infinity),
        30: (2.8, 4.0, 4.6), 90: (2.7, 3.7, 4.2), 180: (2.65, 3.65, 4.15), 365: (2.6, 3.6, 4.1),
    ]
    static let jumpCut = 3.3
    static let spreadCuts = [14: 2.1, 30: 1.7, 90: 1.4]
    static let driftCuts = (likely: 2.7, established: 3.6)
    static let seasonAgreement = 0.6

    public func lastUsableDay(today: Day) -> Day { metric.needsFullDay ? today.previous : today }

    // MARK: Comparing two periods

    public func compare(_ series: DailySeries, period: Int) -> ComparisonResult {
        compare(series.window(endingOn: series.last, days: period), with: series.window(endingOn: series.last - period, days: period), period: period)
    }

    /// The labels are only valid for the lengths in `periods`.
    public func compare(_ now: [Double?], with before: [Double?], period: Int) -> ComparisonResult {
        let a = now.compactMap { $0 }, b = before.compactMap { $0 }, cover = Self.cover[period]!
        guard a.count >= cover, b.count >= cover else {
            return .notEnough(recorded: min(a.count, cover) + min(b.count, cover), needed: 2 * cover)
        }
        let ta = typical(a), tb = typical(b), smallest = smallest(from: tb), change = ta - tb
        let noise = max(scatterSize(a.map { $0 - ta } + b.map { $0 - tb }), smallest / 2)
        let certainty = abs(change) / (noise * (1 / Double(a.count) + 1 / Double(b.count)).squareRoot())
        let size = abs(change) / smallest, k = strictness, cut = Self.cuts[period]!
        var label: Finding.Label?
        if size >= k, certainty >= cut.established * k,
           [a.prefix(a.count / 2), a.dropFirst(a.count / 2)].allSatisfy({ (typical(Array($0)) - tb) * change > 0 }) {
            label = .established
        } else if size >= k, certainty >= cut.likely * k {
            label = .likely
        } else if size >= 0.5 * k, certainty >= cut.early * k {
            label = .early
        }
        return .compared(Comparison(label: label, change: change, size: size, certainty: certainty))
    }

    private func smallest(from level: Double) -> Double { max(metric.smallestChange.size(from: level), 1e-9) }

    // MARK: Findings for the timeframe on screen

    /// `view` is one of `periods`. The series should end on `lastUsableDay`.
    public func findings(_ series: DailySeries, view: Int) -> [Finding] {
        var found = [periodChange(series, view)]
        if view <= 14 { found += [jump(series), run(series, view)] }
        if Self.spreadCuts[view] != nil { found.append(spread(series, view)) }
        if view >= 180 { found += [drift(series, view), lastYear(series, view), season(series)] + records(series, view) }
        return Finding.ranked(found.compactMap { $0 })
    }

    private func finding(_ kind: Finding.Kind, _ label: Finding.Label?, _ change: Double, from level: Double,
                         _ days: ClosedRange<Day>, _ before: ClosedRange<Day>? = nil) -> Finding {
        Finding(metric: metric.id, kind: kind, label: label, change: change, size: abs(change) / smallest(from: level), days: days, comparedWith: before)
    }

    private func span(_ last: Day, _ days: Int) -> ClosedRange<Day> { (last - (days - 1))...last }

    private func periodChange(_ series: DailySeries, _ view: Int) -> Finding? {
        guard case .compared(let c) = compare(series, period: view), let label = c.label else { return nil }
        let shifted = view >= 30 && label > .early ? shiftDate(series, view) : nil
        return Finding(metric: metric.id, kind: .change(shifted: shifted), label: label, change: c.change, size: c.size,
                       days: span(series.last, view), comparedWith: span(series.last - view, view))
    }

    /// The split that best separates the days before it from the days after it.
    private func shiftDate(_ series: DailySeries, _ view: Int) -> Day? {
        let first = series.last - (2 * view - 1)
        let points = span(series.last, 2 * view).compactMap { day in series[day].map { (day, $0) } }
        let edge = max(5, points.count / 10)
        guard points.count > 2 * edge else { return nil }
        // Capping odd days keeps one of them from deciding the date.
        let values = points.map(\.1), middle = median(values), limit = 2.5 * max(scatterSize(values.map { $0 - middle }), 1e-9)
        let capped = values.map { min(max($0, middle - limit), middle + limit) }, all = capped.reduce(0, +)
        var before = 0.0, best = (score: 0.0, day: first)
        for i in 1..<capped.count {
            before += capped[i - 1]
            guard i >= edge, capped.count - i >= edge else { continue }
            let n = Double(i), m = Double(capped.count - i), gap = (all - before) / m - before / n
            let score = gap * gap * n * m
            if score > best.score { best = (score, points[i].0) }
        }
        return best.score > 0 ? best.day : nil
    }

    /// The latest day far outside the 28 before it.
    private func jump(_ series: DailySeries) -> Finding? {
        guard let value = series[series.last] else { return nil }
        let before = series.window(endingOn: series.last - 1, days: 28).compactMap { $0 }
        guard before.count >= 14 else { return nil }
        let level = typical(before), smallest = smallest(from: level), change = value - level
        let noise = max(scatterSize(before.map { $0 - level }), smallest / 2)
        guard abs(change) >= smallest * strictness, abs(change) / noise >= Self.jumpCut * strictness else { return nil }
        return finding(.jump, .early, change, from: level, series.last...series.last, span(series.last - 1, 28))
    }

    /// Six or more recorded days in a row, each higher (or each lower) than the last.
    private func run(_ series: DailySeries, _ view: Int) -> Finding? {
        let points = span(series.last, view).compactMap { day in series[day].map { (day, $0) } }
        guard let last = points.last, last.0 >= series.last - 1 else { return nil }
        var start = points.count - 1
        while start > 0 {
            let step = points[start].1 - points[start - 1].1
            guard step != 0, (last.1 - points[start - 1].1) * step > 0, start == points.count - 1 || (points[start + 1].1 - points[start].1) * step > 0 else { break }
            start -= 1
        }
        let count = points.count - start, change = last.1 - points[start].1
        guard Double(count) >= (6 * strictness).rounded(.up), abs(change) >= smallest(from: points[start].1) * strictness else { return nil }
        return finding(.run(days: count), .early, change, from: points[start].1, points[start].0...last.0)
    }

    private func spread(_ series: DailySeries, _ view: Int) -> Finding? {
        let a = series.window(endingOn: series.last, days: view).compactMap { $0 }
        let b = series.window(endingOn: series.last - view, days: view).compactMap { $0 }
        guard min(a.count, b.count) >= Self.cover[view]! else { return nil }
        func size(_ v: [Double]) -> Double {
            let centre = median(v)
            return 1.2533 * v.reduce(0) { $0 + abs($1 - centre) } / Double(v.count)
        }
        let level = typical(b), was = max(size(b), smallest(from: level) / 4), now = size(a), times = now / was
        guard times >= 1 + (Self.spreadCuts[view]! - 1) * strictness, now - was >= smallest(from: level) / 2 * strictness else { return nil }
        return finding(.moreVariable(times: times), .early, now - was, from: level, span(series.last, view), span(series.last - view, view))
    }

    /// Averages for each seven days, newest last, and their steady slope. A week needs four recorded days.
    public func weekly(_ series: DailySeries, days: Int) -> (averages: [Double?], slope: Double?, certainty: Double) {
        let averages = (0..<(days / 7)).reversed().map { week -> Double? in
            let v = series.window(endingOn: series.last - week * 7, days: 7).compactMap { $0 }
            return v.count >= 4 ? v.reduce(0, +) / Double(v.count) : nil
        }
        let line = steadySlope(averages.enumerated().compactMap { i, y in y.map { (Double(i), $0) } })
        return (averages, line?.slope, line?.certainty ?? 0)
    }

    private func drift(_ series: DailySeries, _ view: Int) -> Finding? {
        let weeks = weekly(series, days: view), recorded = weeks.averages.compactMap { $0 }
        guard let slope = weeks.slope, Double(recorded.count) >= 0.6 * Double(weeks.averages.count) else { return nil }
        let change = slope * Double(weeks.averages.count - 1), size = abs(change) / smallest(from: median(recorded))
        guard size >= strictness, weeks.certainty >= Self.driftCuts.likely * strictness else { return nil }
        return finding(.drift(perWeek: slope), weeks.certainty >= Self.driftCuts.established * strictness ? .established : .likely,
                       change, from: median(recorded), span(series.last, view))
    }

    /// Goes back 364 days, not 365, so weekends line up.
    private func lastYear(_ series: DailySeries, _ view: Int) -> Finding? {
        let length = view >= 365 ? 90 : 30, before = series.last - 364
        guard case .compared(let c) = compare(series.window(endingOn: series.last, days: length),
                                              with: series.window(endingOn: before, days: length), period: length),
              let label = c.label else { return nil }
        return Finding(metric: metric.id, kind: .sameTimeLastYear, label: label, change: c.change, size: c.size,
                       days: span(series.last, length), comparedWith: span(before, length))
    }

    /// Needs two full years that rise and fall together. `change` is the highest month against the lowest.
    private func season(_ series: DailySeries) -> Finding? {
        let monthsBack = 24, step = 365.25 / 12
        var levels: [Double] = []
        for month in (0..<monthsBack).reversed() {
            let last = series.last - Int(Double(month) * step), first = series.last - Int(Double(month + 1) * step) + 1
            let v = (first...last).compactMap { series[$0] }
            guard v.count >= 10 else { return nil }
            levels.append(typical(v))
        }
        // Remove the overall slope, then look for one yearly wave.
        let middle = Double(monthsBack - 1) / 2, mean = levels.reduce(0, +) / Double(monthsBack)
        let xs = levels.indices.map { Double($0) - middle }
        let slope = zip(xs, levels).reduce(0) { $0 + $1.0 * ($1.1 - mean) } / xs.reduce(0) { $0 + $1 * $1 }
        let left = zip(xs, levels).map { $1 - mean - slope * $0 }
        let c = left.enumerated().reduce(0) { $0 + $1.element * cos(2 * .pi * Double($1.offset) / 12) } / 12
        let s = left.enumerated().reduce(0) { $0 + $1.element * sin(2 * .pi * Double($1.offset) / 12) } / 12
        let height = 2 * (c * c + s * s).squareRoot()
        guard correlation(Array(left.prefix(12)), Array(left.suffix(12))) >= Self.seasonAgreement, height >= smallest(from: mean) * strictness else { return nil }
        let peak = (atan2(s, c) / (2 * .pi) * 12 + 12).truncatingRemainder(dividingBy: 12)
        let day = series.last - Int((Double(monthsBack) - 0.5 - peak) * step)
        return finding(.season(highestMonth: day.parts.month), .likely, height, from: mean, span(series.last, 730))
    }

    /// The highest and lowest week on record, if it falls inside the view. Needs a year of history.
    private func records(_ series: DailySeries, _ view: Int) -> [Finding] {
        guard series.values.count >= 365 else { return [] }
        let averages = weekly(series, days: series.values.count).averages
        let weeks = averages.enumerated().compactMap { i, y in y.map { (day: series.last - (averages.count - 1 - i) * 7, value: $0) } }
        guard weeks.count >= 26 else { return [] }
        let level = median(weeks.map(\.value))
        return [(Finding.Kind.lowestWeek, weeks.min { $0.value < $1.value }!), (.highestWeek, weeks.max { $0.value < $1.value }!)].compactMap { kind, week in
            week.day > series.last - view ? finding(kind, nil, week.value - level, from: level, span(week.day, 7)) : nil
        }
    }
}
