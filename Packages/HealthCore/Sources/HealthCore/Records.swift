import Foundation

/// Things in Apple Health that are more than one number, such as a workout or an ECG.
public enum RecordKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case workouts = "Workouts", heartNotices = "Heart notices", ecg = "ECG recordings", hearingTests = "Hearing tests", soundNotices = "Loud sound notices",
         stateOfMind = "State of mind", questionnaires = "Questionnaires", medications = "Medications", cycle = "Cycle events",
         mobilityNotices = "Steadiness notices", vision = "Vision prescriptions"
    public var id: String { rawValue }
    public var category: Metric.Category {
        switch self {
        case .workouts: .activity
        case .heartNotices, .ecg: .heart
        case .hearingTests, .soundNotices: .hearing
        case .stateOfMind, .questionnaires: .wellbeing
        case .medications, .vision: .other
        case .cycle: .cycle
        case .mobilityNotices: .mobility
        }
    }
    public var symbol: String {
        switch self {
        case .workouts: "figure.strengthtraining.traditional"
        case .heartNotices, .soundNotices, .mobilityNotices: "bell"
        case .ecg: "waveform.path.ecg.rectangle"
        case .hearingTests: "ear"
        case .stateOfMind: "face.smiling"
        case .questionnaires: "list.clipboard"
        case .medications: "pills"
        case .cycle: "calendar"
        case .vision: "eyeglasses"
        }
    }
    public var needsOS: Double? { self == .medications ? 26 : nil }
    /// Shown above the list, when the app must not go further than Apple's own result.
    public var caution: String? {
        switch self {
        case .ecg: "These are Apple’s own results. This app does not interpret an ECG. Call 000 if you have chest pain or feel faint."
        case .heartNotices: "Shown only after Apple Health issues one. See your doctor about any irregular rhythm notice."
        case .questionnaires: "A score is not a diagnosis. If you are thinking about harming yourself, call Lifeline on 13 11 14, or 000 if you are in danger."
        case .medications: "A record of what you logged. Never change a medicine without your doctor or pharmacist."
        default: nil
        }
    }
}

public struct HealthRecord: Hashable, Codable, Sendable, Identifiable {
    public struct Fact: Hashable, Codable, Sendable {
        public var name: String, value: String
        public init(_ name: String, _ value: String) { self.name = name; self.value = value }
    }
    public var id: UUID
    public var kind: RecordKind
    public var title: String
    public var start: Date
    public var end: Date
    public var facts: [Fact]
    public var source: String
    public var isStrength: Bool
    public init(id: UUID = UUID(), kind: RecordKind, title: String, start: Date, end: Date, facts: [Fact] = [], source: String, isStrength: Bool = false) {
        self.id = id; self.kind = kind; self.title = title; self.start = start; self.end = end; self.facts = facts; self.source = source; self.isStrength = isStrength
    }
    public var minutes: Double { end.timeIntervalSince(start) / 60 }
}

/// Date of birth and sex, used only to choose a published range. Never saved by the app when it comes from Apple Health.
public struct Profile: Hashable, Codable, Sendable {
    public var born: Day?
    public var sex: Sex?
    public init(born: Day? = nil, sex: Sex? = nil) { self.born = born; self.sex = sex }
    public func person(on day: Day) -> Person { Person(age: born.map { Person.age(born: $0, on: day) }, sex: sex) }
}

/// Values worked out from other metrics when nothing recorded them.
public enum Derived {
    public static func bodyMassIndex(weights: [DailySummary], heights: [DailySummary]) -> [DailySummary] {
        guard let first = heights.first else { return [] }
        var i = 0
        return weights.map { weight in
            while i + 1 < heights.count, heights[i + 1].day <= weight.day { i += 1 }
            let metres = (heights[i].day <= weight.day ? heights[i] : first).value / 100, value = weight.value / (metres * metres)
            return DailySummary(metric: Metric.bodyMassIndex.id, day: weight.day, value: value, low: value, high: value, count: weight.count)
        }
    }
}

/// Readings typed into this app that Apple Health does not hold.
public actor LocalReadings {
    private var readings: [UUID: Reading]
    public init(_ readings: [Reading] = []) { self.readings = Dictionary(readings.map { ($0.id, $0) }, uniquingKeysWith: { $1 }) }
    public func all() -> [Reading] { readings.values.sorted { ($0.start, $0.id.uuidString) < ($1.start, $1.id.uuidString) } }
    public func add(_ reading: Reading) { readings[reading.id] = reading }
    public func remove(_ id: UUID) { readings[id] = nil }
    public func replaceAll(_ new: [Reading]) { readings = Dictionary(new.map { ($0.id, $0) }, uniquingKeysWith: { $1 }) }
    func of(_ metric: MetricID, in span: DateInterval) -> [Reading] {
        readings.values.filter { $0.metric == metric && $0.end >= span.start && $0.start <= span.end }.sorted { $0.start < $1.start }
    }
    func first(_ metric: MetricID) -> Date? { readings.values.filter { $0.metric == metric }.map(\.start).min() }
}

/// Another source plus the readings typed into this app.
public struct CombinedSource: HealthSource {
    let base: any HealthSource
    let local: LocalReadings
    public init(base: any HealthSource, local: LocalReadings) { self.base = base; self.local = local }
    public var name: String { base.name }

    private func isBuiltIn(_ metric: Metric) -> Bool { metric.apple != nil }
    public func requestAccess(to metrics: [Metric]) async throws { try await base.requestAccess(to: metrics.filter(isBuiltIn)) }
    public func firstRecord(of metric: Metric) async throws -> Date? {
        [isBuiltIn(metric) ? try await base.firstRecord(of: metric) : nil, await local.first(metric.id)].compactMap { $0 }.min()
    }
    public func changes(to metric: Metric, since anchor: Data?) async throws -> Changes {
        isBuiltIn(metric) ? try await base.changes(to: metric, since: anchor) : Changes(scope: .everything, anchor: Data())
    }
    public func readings(of metric: Metric, in span: DateInterval) async throws -> [Reading] {
        (isBuiltIn(metric) ? try await base.readings(of: metric, in: span) : []) + (await local.of(metric.id, in: span))
    }
    public func sleep(in span: DateInterval) async throws -> [SleepSegment] { try await base.sleep(in: span) }
    public func requestRecords(_ kind: RecordKind) async throws { try await base.requestRecords(kind) }
    public func records(_ kind: RecordKind, in span: DateInterval) async throws -> [HealthRecord] { try await base.records(kind, in: span) }
    public func profile() async throws -> Profile { try await base.profile() }
    public func canSave(_ metric: Metric) -> Bool { isBuiltIn(metric) && base.canSave(metric) }
    public func save(_ readings: [Reading]) async throws { try await base.save(readings) }
    public func saveSleep(_ span: DateInterval) async throws { try await base.saveSleep(span) }
    public func delete(_ reading: Reading) async throws {
        if reading.source == .typedHere { await local.remove(reading.id) } else { try await base.delete(reading) }
    }
    /// Not used where there are typed readings, because the source's own totals would miss them.
    public func totals(of metric: Metric, days: ClosedRange<Day>, zones: TimeZoneHistory) async throws -> [DailySummary]? {
        guard isBuiltIn(metric), await local.of(metric.id, in: zones.interval(days)).isEmpty else { return nil }
        return try await base.totals(of: metric, days: days, zones: zones)
    }
}
