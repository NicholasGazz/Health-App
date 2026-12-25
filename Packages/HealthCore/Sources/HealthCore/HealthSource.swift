import Foundation

/// What changed since the last time a source was asked.
public struct Changes: Sendable {
    public enum Scope: Sendable, Equatable {
        /// Only these days need working out again.
        case days(Set<Day>)
        case everything
    }
    public var scope: Scope
    /// Handed back next time, so only newer changes are returned.
    public var anchor: Data
    public init(scope: Scope, anchor: Data) { self.scope = scope; self.anchor = anchor }
}

/// The only way the app reaches health data. HealthKit, an export file, a Shortcut or
/// sample data can each sit behind it without the rest of the app changing.
public protocol HealthSource: Sendable {
    var name: String { get }
    func requestAccess(to metrics: [Metric]) async throws
    func firstRecord(of metric: Metric) async throws -> Date?
    func changes(to metric: Metric, since anchor: Data?) async throws -> Changes
    /// Every reading that touches this time, including ones that start before it or end after it.
    func readings(of metric: Metric, in span: DateInterval) async throws -> [Reading]
    func sleep(in span: DateInterval) async throws -> [SleepSegment]
    /// Daily totals the source works out itself, or nil if it cannot. Apple's own totals match the Health app.
    func totals(of metric: Metric, days: ClosedRange<Day>, zones: TimeZoneHistory) async throws -> [DailySummary]?
    /// Asks for access to records of this kind, the first time they are opened.
    func requestRecords(_ kind: RecordKind) async throws
    /// Newest first.
    func records(_ kind: RecordKind, in span: DateInterval) async throws -> [HealthRecord]
    func profile() async throws -> Profile
    func canSave(_ metric: Metric) -> Bool
    /// Readings given together belong together, such as both numbers of a blood pressure.
    func save(_ readings: [Reading]) async throws
    /// One night, from falling asleep to waking.
    func saveSleep(_ span: DateInterval) async throws
    /// Only for readings this app added.
    func delete(_ reading: Reading) async throws
}

public enum SourceProblem: Error, Equatable { case readOnly }

extension HealthSource {
    public func totals(of metric: Metric, days: ClosedRange<Day>, zones: TimeZoneHistory) async throws -> [DailySummary]? { nil }
    public func requestRecords(_ kind: RecordKind) async throws {}
    public func records(_ kind: RecordKind, in span: DateInterval) async throws -> [HealthRecord] { [] }
    public func profile() async throws -> Profile { Profile() }
    public func canSave(_ metric: Metric) -> Bool { false }
    public func save(_ readings: [Reading]) async throws { throw SourceProblem.readOnly }
    public func saveSleep(_ span: DateInterval) async throws { throw SourceProblem.readOnly }
    public func delete(_ reading: Reading) async throws { throw SourceProblem.readOnly }
}

/// Where daily summaries, corrections and progress are kept.
public protocol SummaryStore: Sendable {
    /// In day order.
    func summaries(of metric: MetricID, in days: ClosedRange<Day>) async throws -> [DailySummary]
    /// Removes everything stored for these days, then saves the new values.
    func replace(_ metric: MetricID, days: ClosedRange<Day>, with summaries: [DailySummary]) async throws
    func anchor(for metric: MetricID) async throws -> Data?
    func setAnchor(_ anchor: Data?, for metric: MetricID) async throws
    func corrections(for metric: MetricID) async throws -> [Correction]
    func save(_ correction: Correction) async throws
    func removeCorrection(of reading: UUID) async throws
}

/// Keeps everything in memory, for sample data and tests.
public actor MemoryStore: SummaryStore {
    private var days: [MetricID: [Day: DailySummary]] = [:]
    private var anchors: [MetricID: Data] = [:]
    private var changes: [UUID: Correction] = [:]
    public init() {}

    public func summaries(of metric: MetricID, in range: ClosedRange<Day>) -> [DailySummary] {
        (days[metric] ?? [:]).values.filter { range.contains($0.day) }.sorted { $0.day < $1.day }
    }
    public func replace(_ metric: MetricID, days range: ClosedRange<Day>, with summaries: [DailySummary]) {
        var kept = days[metric] ?? [:]
        for day in range { kept[day] = nil }
        for summary in summaries { kept[summary.day] = summary }
        days[metric] = kept
    }
    public func anchor(for metric: MetricID) -> Data? { anchors[metric] }
    public func setAnchor(_ anchor: Data?, for metric: MetricID) { anchors[metric] = anchor }
    public func corrections(for metric: MetricID) -> [Correction] { changes.values.filter { $0.metric == metric } }
    public func save(_ correction: Correction) { changes[correction.reading] = correction }
    public func removeCorrection(of reading: UUID) { changes[reading] = nil }
}
