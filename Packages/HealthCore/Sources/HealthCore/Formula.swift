public enum FormulaToken: Hashable, Codable, Sendable {
    case metric(MetricID), number(Double), plus, minus, times, divide, open, close
}

/// A sum the owner wrote. It either parses completely or is refused.
public struct Formula: Hashable, Sendable {
    private indirect enum Part: Hashable, Sendable { case metric(MetricID), number(Double), negative(Part), pair(FormulaToken, Part, Part) }
    private let root: Part
    public let metrics: Set<MetricID>

    public init?(_ tokens: [FormulaToken]) {
        var i = 0
        func peek() -> FormulaToken? { i < tokens.count ? tokens[i] : nil }
        func atom() -> Part? {
            guard let token = peek() else { return nil }
            i += 1
            switch token {
            case .metric(let id): return .metric(id)
            case .number(let n): return .number(n)
            case .minus: return atom().map(Part.negative)
            case .open:
                guard let inside = sum(), peek() == .close else { return nil }
                i += 1
                return inside
            default: return nil
            }
        }
        func chain(_ operators: [FormulaToken], _ next: () -> Part?) -> Part? {
            guard var left = next() else { return nil }
            while let sign = peek(), operators.contains(sign) {
                i += 1
                guard let right = next() else { return nil }
                left = .pair(sign, left, right)
            }
            return left
        }
        func product() -> Part? { chain([.times, .divide], atom) }
        func sum() -> Part? { chain([.plus, .minus], product) }
        guard let root = sum(), i == tokens.count else { return nil }
        self.root = root
        metrics = Set(tokens.compactMap { if case .metric(let id) = $0 { id } else { nil } })
    }

    /// Nil when anything it needs is missing.
    public func value(_ lookup: (MetricID) -> Double?) -> Double? {
        func work(_ part: Part) -> Double? {
            switch part {
            case .metric(let id): return lookup(id)
            case .number(let n): return n
            case .negative(let inside): return work(inside).map { -$0 }
            case .pair(let sign, let a, let b):
                guard let x = work(a), let y = work(b) else { return nil }
                switch sign {
                case .plus: return x + y
                case .minus: return x - y
                case .times: return x * y
                default: return y == 0 ? nil : x / y
                }
            }
        }
        return work(root)
    }

    /// A day with any part missing is left blank.
    public func series(for id: MetricID, _ inputs: [MetricID: DailySeries]) -> [DailySummary] {
        let used = metrics.compactMap { inputs[$0] }
        guard used.count == metrics.count, let first = used.map(\.first).max(), let last = used.map(\.last).min(), first <= last else { return [] }
        return (first...last).compactMap { day in
            value { inputs[$0]?[day] }.map { DailySummary(metric: id, day: day, value: $0, low: $0, high: $0, count: 1) }
        }
    }
}

/// A metric the owner made. It has trends, but never a health status.
public struct CustomMetric: Hashable, Codable, Sendable, Identifiable {
    public enum Kind: Hashable, Codable, Sendable { case typed(adds: Bool), formula([FormulaToken]) }
    public var id: MetricID
    public var name: String
    public var unit: String
    public var decimals: Int
    public var kind: Kind
    /// Copied from a lab report. Shown beside the value, never used to judge it.
    public var printedRange: String?
    public init(id: MetricID? = nil, name: String, unit: String, decimals: Int = 1, kind: Kind, printedRange: String? = nil) {
        self.id = id ?? MetricID(rawValue: "custom.\(UInt64.random(in: .min ... .max))")
        self.name = name; self.unit = unit; self.decimals = decimals; self.kind = kind; self.printedRange = printedRange
    }

    /// No measurement error is known for it, so the smallest change is 5% of its level.
    public var metric: Metric {
        let adds = if case .typed(adds: true) = kind { true } else { false }
        return Metric(id, name, DisplayUnit(unit), adds ? .total : .average, .relative(0.05), decimals: decimals, symbol: "function")
    }
    public var formula: Formula? { if case .formula(let tokens) = kind { Formula(tokens) } else { nil } }
}
