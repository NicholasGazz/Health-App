/// One value a day, oldest first. A missing day is nil, never zero.
public struct DailySeries: Hashable, Sendable {
    public var first: Day
    public var values: [Double?]

    public init(first: Day, values: [Double?]) { self.first = first; self.values = values }

    /// Fills the days between summaries with gaps, up to `last`.
    public init(_ summaries: [DailySummary], through last: Day) {
        first = min(summaries.map(\.day).min() ?? last, last)
        values = Array(repeating: nil, count: last.ordinal - first.ordinal + 1)
        for summary in summaries where summary.day <= last { values[summary.day.ordinal - first.ordinal] = summary.value }
    }

    /// What was known by the end of that day. Nil if nothing had been recorded.
    public func through(_ day: Day) -> DailySeries? {
        day < first ? nil : day >= last ? self : DailySeries(first: first, values: Array(values.prefix(day.ordinal - first.ordinal + 1)))
    }

    public var last: Day { first + (values.count - 1) }

    public subscript(day: Day) -> Double? {
        let i = day.ordinal - first.ordinal
        return values.indices.contains(i) ? values[i] : nil
    }

    public func window(endingOn day: Day, days: Int) -> [Double?] { ((day - (days - 1))...day).map { self[$0] } }
}
