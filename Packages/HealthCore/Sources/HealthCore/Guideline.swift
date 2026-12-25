import Foundation

public enum Sex: String, Codable, Sendable { case female, male }

/// Read from Apple Health while the app runs. Never saved.
public struct Person: Hashable, Sendable {
    public var age: Int?
    public var sex: Sex?
    public init(age: Int?, sex: Sex?) { self.age = age; self.sex = sex }

    public static func age(born: Day, on day: Day) -> Int {
        let (b, d) = (born.parts, day.parts)
        return d.year - b.year - ((d.month, d.day) < (b.month, b.day) ? 1 : 0)
    }
}

public enum GuidelineStatus: String, Codable, Sendable, CaseIterable {
    case within, slightlyOutside, wellOutside
    /// The source gives one limit only, so "slight" or "serious" would be invented.
    case outside
    /// Outside the range, but the source says it is often normal.
    case note
    case noGuideline

    public var name: String {
        switch self {
        case .within: "Within guideline"
        case .slightlyOutside: "Slightly outside"
        case .wellOutside: "Well outside"
        case .outside: "Outside guideline"
        case .note: "Often normal"
        case .noGuideline: "No guideline available"
        }
    }
    public var isOutside: Bool { self == .slightlyOutside || self == .wellOutside || self == .outside }
}

/// The part of a chart to shade. An open end is nil.
public struct GuidelineBand: Hashable, Sendable {
    public var low: Double?
    public var high: Double?
    public init(low: Double?, high: Double?) { self.low = low; self.high = high }
}

/// One published range, already matched to age and sex. Values are in the metric's stored unit.
public struct Guideline: Hashable, Sendable {
    public struct Step: Hashable, Sendable {
        public var status: GuidelineStatus
        var from: Double?, to: Double?, below: Double?
        public var text: String?
        func holds(_ v: Double) -> Bool { v >= from ?? -.infinity && v <= to ?? .infinity && v < below ?? .infinity }
    }
    /// What sort of statement this is, so a study is never read as a target.
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case guideline, typical, research, definition, help, none
        public var name: String {
            switch self {
            case .guideline: "Health guideline"
            case .typical: "Typical values, not a target"
            case .research: "What research found"
            case .definition: "How it is defined"
            case .help: "When to get help"
            case .none: "No published range"
            }
        }
    }
    public var metric: MetricID
    public var kind: Kind
    public var title: String
    public var shown: String
    /// The first step that fits is used.
    public var steps: [Step]
    /// Published typical values. Not a health target.
    public var typical: ClosedRange<Double>?
    public var reason: String?
    public var sourceName: String
    public var date: String
    public var url: URL?
    public var checked: String
    public var note: String
    public var appliesTo: String
    /// Published wording of each limit, as in docs/phase1/guidelines.md.
    public var limits: [(name: String, text: String)] {
        [("Within", within), ("Slightly outside", slightly), ("Well outside", well)].filter { !$0.1.isEmpty }
    }
    var within: String, slightly: String, well: String

    public var band: GuidelineBand? {
        guard let i = steps.firstIndex(where: { $0.status == .within }) else { return nil }
        // A step before it can take the lower end, such as "under 18.5" before "under 25".
        let low = steps[i].from ?? steps[..<i].compactMap { $0.to ?? $0.below }.max()
        return GuidelineBand(low: low, high: steps[i].to ?? steps[i].below)
    }
}

public struct Assessment: Hashable, Sendable {
    public var status: GuidelineStatus
    public var guideline: Guideline?
    /// Why there is no status, when there is none.
    public var reason: String?
    /// What to print beside the symbol.
    public var label: String
}

/// Every published range, read from Resources/guidelines.json.
public struct GuidelineBook: Sendable {
    public struct Entry: Sendable {
        public var metric: MetricID
        public var hasBands: Bool { !(limit.bands ?? []).isEmpty }
        public var source: String { rule.source }
        public var url: URL? { URL(string: rule.url) }
        let limit: Limit, rule: Rule
        var isExtra: Bool { limit.extra ?? false }
        func fits(_ person: Person) -> Bool { limit.fits(age: person.age) && (limit.sex == nil || limit.sex == person.sex) }
    }
    struct File: Decodable { var compiled, status: String; var rules: [Rule] }
    struct Rule: Decodable {
        var group, metric, within, slightly_outside, well_outside, source, source_date, url, checked, note: String
        var kind: Guideline.Kind?
        var limits: [Limit]?
    }
    struct Limit: Decodable {
        struct Band: Decodable { var status: GuidelineStatus; var from: Double?; var to: Double?; var below: Double?; var text: String? }
        var metric: String
        var sex: Sex?
        var ages: [Int]?
        var bands: [Band]?
        var typical: [Double]?
        var shown: String?
        var reason: String?
        var reference: String?
        /// Context only. It is listed under the main guideline and never judges a value.
        var extra: Bool?
        func fits(age: Int?) -> Bool { ages.map { r in age.map { $0 >= r[0] && $0 <= r[1] } ?? false } ?? true }
    }
    public struct SourceRow: Sendable, Identifiable {
        public var id: Int
        public var kind: Guideline.Kind
        public var group, metric, within, slightly, well, source, date, checked, note: String
        public var url: URL?
    }

    public let compiled: String
    /// Who has checked the list, in one line.
    public let status: String
    public let entries: [Entry]
    public let rows: [SourceRow]
    let references: [String: ReferenceTable]

    public static let standard: GuidelineBook = {
        let url = Bundle.module.url(forResource: "guidelines", withExtension: "json")!
        // The file ships inside the app and is read by the tests, so a failure here cannot reach a phone.
        return try! GuidelineBook(Data(contentsOf: url))
    }()

    init(_ data: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        compiled = file.compiled
        status = file.status
        entries = file.rules.flatMap { rule in (rule.limits ?? []).map { Entry(metric: MetricID(rawValue: $0.metric), limit: $0, rule: rule) } }
        rows = file.rules.enumerated().map { i, r in
            SourceRow(id: i, kind: r.kind ?? Self.kind(of: r, r.limits?.first), group: r.group, metric: r.metric, within: r.within, slightly: r.slightly_outside, well: r.well_outside,
                      source: r.source, date: r.source_date, checked: r.checked, note: r.note, url: URL(string: r.url))
        }
        let all = try JSONDecoder().decode(ReferenceFile.self, from: data)
        references = ["vo2max_reference": all.vo2max_reference, "hrv_reference": all.hrv_reference,
                      "resting_heart_rate_reference": all.resting_heart_rate_reference, "walking_speed_reference": all.walking_speed_reference.asTable]
    }

    /// The one that sets the status and the shading.
    public func guideline(for metric: MetricID, person: Person) -> Guideline? {
        entries.first { $0.metric == metric && !$0.isExtra && $0.fits(person) }.map { make($0, person) }
    }
    /// Everything published that applies to this person. The main one comes first. The rest are context and never judge a value.
    public func guidelines(for metric: MetricID, person: Person) -> [Guideline] {
        let more = entries.filter { $0.metric == metric && $0.isExtra && $0.fits(person) }.map { make($0, person) }
        return [guideline(for: metric, person: person)].compactMap { $0 } + more
    }

    private static func kind(of rule: Rule, _ limit: Limit?) -> Guideline.Kind {
        if let kind = rule.kind { return kind }
        guard let limit else { return rule.within.hasPrefix("No guideline") ? .none : .guideline }
        if !(limit.bands ?? []).isEmpty { return .guideline }
        return limit.typical != nil || limit.reference != nil ? .typical : limit.shown == nil ? .none : .guideline
    }

    public func assess(_ metric: MetricID, _ value: Double, for person: Person) -> Assessment {
        guard let guideline = guideline(for: metric, person: person) else {
            let known = entries.filter { $0.metric == metric && !$0.isExtra }
            let reason = if known.isEmpty { "No published range was found for this measurement." }
                else if person.age == nil, known.contains(where: { $0.limit.ages != nil }) { "Share your date of birth in Apple Health to choose the right range." }
                else if person.sex == nil, known.contains(where: { $0.limit.sex != nil }) { "Share your sex in Apple Health to choose the right range." }
                else { "No range was found for your age." }
            return Assessment(status: .noGuideline, reason: reason, label: GuidelineStatus.noGuideline.name)
        }
        guard let step = guideline.steps.first(where: { $0.holds(value) }) else {
            return Assessment(status: .noGuideline, guideline: guideline, reason: guideline.reason, label: GuidelineStatus.noGuideline.name)
        }
        return Assessment(status: step.status, guideline: guideline, label: step.text ?? step.status.name)
    }

    private func make(_ entry: Entry, _ person: Person) -> Guideline {
        let limit = entry.limit, rule = entry.rule
        var typical = limit.typical.map { $0[0]...$0[1] }, shown = limit.shown ?? "No guideline available", reason = limit.reason
        if let name = limit.reference, let table = references[name] {
            let unit = Metric.byID[entry.metric]?.unit.symbol ?? ""
            if let sex = person.sex, let age = person.age, let row = table.row(sex: sex, age: age) {
                if let low = table.value(25, in: row), let high = table.value(75, in: row) {
                    typical = low...high
                    shown = "Typical \(plain(low)) to \(plain(high)) \(unit)"
                } else if let only = row.first {
                    shown = "Typical \(String(format: "%.1f", only * 3.6)) \(unit)"
                }
            } else {
                reason = person.age == nil || person.sex == nil
                    ? "Share your date of birth and sex in Apple Health to see typical values." : "No typical values were published for your age and sex."
            }
        }
        let who = [limit.sex.map { $0 == .male ? "Men" : "Women" }, limit.ages.map { $0[1] >= 120 ? "\($0[0]) and over" : "\($0[0]) to \($0[1])" }].compactMap { $0 }
        return Guideline(metric: entry.metric, kind: Self.kind(of: rule, limit), title: rule.metric, shown: shown,
                         steps: (limit.bands ?? []).map { Guideline.Step(status: $0.status, from: $0.from, to: $0.to, below: $0.below, text: $0.text) },
                         typical: typical, reason: reason, sourceName: rule.source, date: rule.source_date, url: URL(string: rule.url),
                         checked: rule.checked, note: rule.note, appliesTo: who.isEmpty ? "Everyone" : who.joined(separator: ", "),
                         within: rule.within, slightly: rule.slightly_outside, well: rule.well_outside)
    }

    private func plain(_ value: Double) -> String { value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value) }
}

extension Guideline {
    public static func == (a: Guideline, b: Guideline) -> Bool { a.metric == b.metric && a.title == b.title && a.shown == b.shown && a.appliesTo == b.appliesTo }
    public func hash(into hasher: inout Hasher) { hasher.combine(metric); hasher.combine(title); hasher.combine(appliesTo) }
}

/// Published values by sex and age group.
public struct ReferenceTable: Decodable, Sendable {
    var percentiles: [Int]?
    var values: [String: [String: [Double]]]

    struct Row: Sendable { var ages: ClosedRange<Int>; var values: [Double] }

    func rows(_ sex: Sex) -> [Row] {
        (values[sex == .male ? "men" : "women"] ?? [:]).map { key, row in
            let ends = key.split(separator: "-").compactMap { Int($0) }
            return Row(ages: ends[0]...ends[1], values: row)
        }.sorted { $0.ages.lowerBound < $1.ages.lowerBound }
    }
    func row(sex: Sex, age: Int) -> [Double]? { rows(sex).first { $0.ages.contains(age) }?.values }
    func value(_ percentile: Int, in row: [Double]) -> Double? { percentiles?.firstIndex(of: percentile).map { row[$0] } }

    /// Moves smoothly between the middles of the age groups, so a birthday never causes a step.
    func smooth(_ percentile: Int, sex: Sex, age: Double) -> Double? {
        guard let i = percentiles?.firstIndex(of: percentile) else { return nil }
        // Groups are named 18-29 or 20-29; both are centred on 25 as in docs/phase1/method_check.py.
        let points = rows(sex).map { (x: Double($0.ages.upperBound) - 4, y: $0.values[i]) }
        guard let first = points.first, let last = points.last else { return nil }
        if age <= first.x { return first.y }
        for (a, b) in zip(points, points.dropFirst()) where age <= b.x { return a.y + (b.y - a.y) * (age - a.x) / (b.x - a.x) }
        return last.y
    }
}

private struct ReferenceFile: Decodable {
    struct Averages: Decodable {
        var values: [String: [String: Double]]
        var asTable: ReferenceTable { ReferenceTable(percentiles: nil, values: values.mapValues { $0.mapValues { [$0] } }) }
    }
    var vo2max_reference, hrv_reference, resting_heart_rate_reference: ReferenceTable
    var walking_speed_reference: Averages
}
