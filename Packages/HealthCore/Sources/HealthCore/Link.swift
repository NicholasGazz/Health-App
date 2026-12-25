import Foundation

/// Two metrics that often move together. This never shows that one causes the other.
public struct MetricLink: Hashable, Sendable {
    public var strength: Double
    public var together: Bool
    public var sharedDays: Int

    static let certaintyNeeded = 4.0
    static let strengthNeeded = 0.35

    public static func between(_ a: DailySeries, _ b: DailySeries, days: Int) -> MetricLink? {
        let last = min(a.last, b.last)
        let x = withoutTrend(a, last, days), y = withoutTrend(b, last, days)
        let shared = zip(x, y).compactMap { x, y in x.flatMap { x in y.map { (x, $0) } } }
        guard shared.count >= 60 else { return nil }
        let r = correlation(ranks(shared.map(\.0)), ranks(shared.map(\.1)))
        // Days that resemble the day before carry less information.
        let echo = min(max(carryOver(x) * carryOver(y), 0), 0.9)
        let useful = Double(shared.count) * (1 - echo) / (1 + echo)
        let certainty = atanh(min(abs(r), 0.999)) * max(useful - 3, 1).squareRoot()
        guard abs(r) >= strengthNeeded, certainty >= certaintyNeeded else { return nil }
        return MetricLink(strength: abs(r), together: r > 0, sharedDays: shared.count)
    }

    /// Each day against the four weeks around it, so two slow drifts do not look like a link.
    private static func withoutTrend(_ series: DailySeries, _ last: Day, _ days: Int) -> [Double?] {
        ((last - (days - 1))...last).map { day in
            guard let value = series[day] else { return nil }
            let around = ((day - 14)...(day + 14)).compactMap { series[$0] }
            // Near either end the days sit mostly on one side, so a slope is removed instead of a level.
            guard around.count >= 10 else { return nil }
            let points = ((day - 14)...(day + 14)).compactMap { d in series[d].map { (Double(d.ordinal - day.ordinal), $0) } }
            let n = Double(points.count), mx = points.reduce(0) { $0 + $1.0 } / n, my = points.reduce(0) { $0 + $1.1 } / n
            let slope = points.reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) } / points.reduce(0) { $0 + ($1.0 - mx) * ($1.0 - mx) }
            return value - (my - slope * mx)
        }
    }

    private static func carryOver(_ values: [Double?]) -> Double {
        let pairs = zip(values, values.dropFirst()).compactMap { a, b in a.flatMap { a in b.map { (a, $0) } } }
        return pairs.count > 10 ? correlation(pairs.map(\.0), pairs.map(\.1)) : 0
    }
}
