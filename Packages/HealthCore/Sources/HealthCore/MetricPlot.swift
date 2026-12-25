import Foundation

/// Everything a chart draws for one metric over one period.
public struct MetricPlot: Hashable, Sendable {
    public struct Point: Hashable, Sendable, Identifiable {
        /// Where it is drawn: the last day it covers.
        public var day: Day
        public var days: ClosedRange<Day>
        public var value: Double?
        public var id: Day { day }
    }
    public struct Label: Hashable, Sendable, Identifiable { public var day: Day; public var text: String; public var id: Day { day } }

    public let timeframe: Timeframe
    public let days: ClosedRange<Day>
    public let points: [Point]
    /// The year before, drawn on this year's days. Empty for other periods.
    public let before: [Point]
    public let axis: ChartAxis
    public let band: GuidelineBand?
    /// The typical day in this period.
    public let usual: Double?
    public let lowest: Double?
    public let highest: Double?
    public let recorded: Int
    public var daysEach: Int { points.last.map { $0.days.upperBound.ordinal - $0.days.lowerBound.ordinal + 1 } ?? 1 }

    public init(_ series: DailySeries, metric: Metric, timeframe: Timeframe, end: Day, from: Day? = nil, band: GuidelineBand?, format: ValueFormat? = nil) {
        // Chosen dates replace the timeframe's own length.
        let first = from.map { min($0, end) } ?? timeframe.days.map { end - ($0 - 1) } ?? min(series.first, end)
        let days = first...end, length = end.ordinal - first.ordinal + 1
        let each = length <= 200 ? 1 : length <= 1100 ? 7 : 30
        func points(shift: Int) -> [Point] {
            stride(from: end, through: first, by: -each).reversed().map { last in
                let from = max(first, last - (each - 1))
                let values = (from...last).compactMap { series[$0 - shift] }
                return Point(day: last, days: from...last, value: values.isEmpty ? nil : each == 1 ? values[0] : values.reduce(0, +) / Double(values.count))
            }
        }
        self.timeframe = timeframe; self.days = days; self.band = band
        self.points = points(shift: 0)
        let earlier = timeframe == .year && from == nil ? points(shift: 365) : []
        before = earlier.contains { $0.value != nil } ? earlier : []
        let values = days.compactMap { series[$0] }
        recorded = values.count
        usual = values.isEmpty ? nil : typical(values)
        lowest = values.min(); highest = values.max()
        axis = Self.axis((self.points + before).compactMap(\.value), format ?? ValueFormat(metric), band)
    }

    /// Shows the guideline only when it is close enough not to flatten the readings.
    static func axis(_ values: [Double], _ format: ValueFormat, _ band: GuidelineBand?) -> ChartAxis {
        let metric = format.metric
        var low = values.min() ?? band?.low ?? 0, high = values.max() ?? band?.high ?? 1
        if metric.rule == .total { low = min(0, low) }
        let least = max(4 * metric.smallestChange.size(from: high), (high - low))
        for edge in [band?.low, band?.high].compactMap({ $0 }) where max(high, edge) - min(low, edge) <= 3 * least {
            low = min(low, edge); high = max(high, edge)
        }
        // Marks are round in the unit on screen, then turned back into the stored unit.
        var axis = ChartAxis(low: format.shown(low), high: format.shown(high), durations: format.isDuration)
        axis.low = format.stored(axis.low); axis.high = format.stored(axis.high); axis.marks = axis.marks.map(format.stored)
        return axis
    }

    public var gaps: [ClosedRange<Day>] {
        guard daysEach == 1 else { return [] }
        return points.reduce(into: []) { found, point in
            guard point.value == nil else { return }
            if let last = found.last, last.upperBound.next == point.day { found[found.count - 1] = last.lowerBound...point.day } else { found.append(point.day...point.day) }
        }
    }
    /// Points that can be joined by a line without crossing a gap.
    public var runs: [[Point]] { Self.runs(points) }
    public static func runs(_ points: [Point]) -> [[Point]] {
        points.split { $0.value == nil }.map(Array.init)
    }

    public var labels: [Label] {
        if days.upperBound.ordinal - days.lowerBound.ordinal < 7 { return days.map { Label(day: $0, text: String($0.weekdayName.prefix(3))) } }
        let length = days.upperBound.ordinal - days.lowerBound.ordinal, count = min(3, max(length, 1))
        return (0...count).map { i in
            let day = days.lowerBound + length * i / count
            return Label(day: day, text: length > 200 ? "\(day.monthName.prefix(3)) \(String(day.parts.year).suffix(2))" : day.short)
        }
    }

    public var title: String {
        let a = days.lowerBound, b = days.upperBound
        if a == b { return a.withWeekday }
        return a.ordinal < b.ordinal - 200 ? "\(a.monthName.prefix(3)) \(a.parts.year) to \(b.monthName.prefix(3)) \(b.parts.year)" : "\(a.short) to \(b.short)"
    }

    public func spoken(name: String, format: ValueFormat, guideline: String?) -> String {
        let length = days.upperBound.ordinal - days.lowerBound.ordinal + 1
        guard let usual, let lowest, let highest else { return "\(name), \(title). No data available, or access is off." }
        return "\(name), \(title). \(recorded) of \(length) \(format.metric.isNightly ? "nights" : "days") recorded. Usually \(format.text(usual)), from \(format.text(lowest)) to \(format.text(highest))."
            + (guideline.map { " Guideline \($0)." } ?? "")
    }
}

extension Timeframe {
    /// Where the period ends after stepping, never past today.
    public func moved(_ end: Day, by steps: Int, today: Day, first: Day) -> Day {
        guard let days else { return today }
        return min(end + steps * days, today)
    }
    public func canMove(_ end: Day, by steps: Int, today: Day, first: Day) -> Bool {
        guard let days else { return false }
        return steps > 0 ? end < today : end - days >= first
    }
}
