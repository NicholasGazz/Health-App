import Foundation

/// Written in advance for each metric, in Resources/explanations.json.
public struct Explanation: Hashable, Codable, Sendable {
    /// One thing that moves the figure.
    public struct Change: Hashable, Codable, Sendable {
        public enum Way: String, Codable, Sendable { case raises, lowers, either }
        public var name: String
        public var way: Way
        /// How soon it shows, such as "Same night" or "Over months".
        public var when: String
        public var why: String
    }
    public var what: String
    public var why: String
    /// Where the figure comes from, and where it can be wrong.
    public var how: String
    /// How to tell a real change from an ordinary wobble.
    public var read: String
    public var changes: [Change]
    public var act: [String]
    public var doctor: String
    /// Other metrics worth reading beside this one.
    public var see: [MetricID]

    public var raises: [Change] { changes.filter { $0.way == .raises } }
    public var lowers: [Change] { changes.filter { $0.way == .lowers } }
    public var eitherWay: [Change] { changes.filter { $0.way == .either } }

    static let all: [MetricID: Explanation] = {
        let url = Bundle.module.url(forResource: "explanations", withExtension: "json")!
        // The file ships inside the app and is read by the tests, so a failure here cannot reach a phone.
        let found = try! JSONDecoder().decode([String: Explanation].self, from: Data(contentsOf: url))
        return Dictionary(uniqueKeysWithValues: found.map { (MetricID(rawValue: $0.key), $0.value) })
    }()
    public static func of(_ metric: MetricID) -> Explanation? { all[metric] }
}

/// What the latest value means, in words worked out from the guideline and the recent record.
public struct Meaning: Hashable, Sendable {
    public var text: String
    public var assessment: Assessment?

    public static func of(_ series: DailySeries, metric: Metric, person: Person, format: ValueFormat, book: GuidelineBook = .standard) -> Meaning {
        let recorded = series.values.compactMap { $0 }
        guard let value = recorded.last else { return Meaning(text: "No data available, or access is off.") }
        let found = book.assess(metric.id, value, for: person), night = metric.isNightly
        let latest = night && series[series.last] != nil ? "Last night" : "Your latest reading"

        guard found.status != .noGuideline else {
            let month = series.window(endingOn: series.last, days: 30).compactMap { $0 }
            let usual = month.count >= 7 ? " Your typical value over the last 30 days is \(format.text(typical(month)))." : ""
            return Meaning(text: (found.reason ?? "No guideline is available.") + usual, assessment: found)
        }

        let fortnight = recorded.suffix(14), days = night ? "nights" : "days"
        guard found.status.isOutside else {
            if found.status == .note {
                return Meaning(text: "\(latest) is below the guideline. \(found.guideline?.note ?? "")".trimmingCharacters(in: .whitespaces), assessment: found)
            }
            let inside = fortnight.filter { book.assess(metric.id, $0, for: person).status == .within }.count
            let start = "\(latest) \(latest == "Last night" ? "was" : "is") within the guideline"
            guard fortnight.count >= 3 else { return Meaning(text: start + ".", assessment: found) }
            return Meaning(text: inside == fortnight.count ? "\(start), and so were all \(inside) of your last recorded \(days)."
                : "\(start). So were \(inside) of your last \(fortnight.count) recorded \(days).", assessment: found)
        }

        var gap = "outside"
        if let band = found.guideline?.band {
            if let low = band.low, value < low { gap = "\(format.amount(low - value)) under" }
            if let high = band.high, value >= high { gap = value == high ? "at the limit of" : "\(format.amount(value - high)) over" }
        }
        let start = "\(latest) was \(gap) the guideline. "
        if found.status == .wellOutside {
            return Meaning(text: start + "Check it again, and see whether it stays there, before drawing conclusions.", assessment: found)
        }
        let outside = fortnight.filter { book.assess(metric.id, $0, for: person).status.isOutside }.count
        return Meaning(text: start + (outside * 2 > fortnight.count && fortnight.count >= 5
            ? "So were \(outside) of your last \(fortnight.count) recorded \(days), which matters more than any single \(night ? "night" : "day")."
            : "One reading like this is common, so see whether it continues."), assessment: found)
    }
}
