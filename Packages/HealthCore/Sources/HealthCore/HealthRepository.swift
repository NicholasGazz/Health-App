import Foundation

/// Keeps daily summaries up to date, reading only what changed.
public actor HealthRepository {
    /// Days read at a time, so recent days appear first and memory stays low.
    static let block = 120
    /// Long enough to hold any night that touches the days being worked out.
    static let nightMargin: TimeInterval = 36 * 3600

    private let source: any HealthSource
    private let store: any SummaryStore
    private let summariser: Summariser
    private var zones: TimeZoneHistory

    public init(source: any HealthSource, store: any SummaryStore, zones: TimeZoneHistory, summariser: Summariser = Summariser()) {
        self.source = source; self.store = store; self.zones = zones; self.summariser = summariser
    }

    public func use(_ zones: TimeZoneHistory) { self.zones = zones }

    /// Progress runs from 0 to 1. The place reached is saved only at the end, so an interrupted
    /// load starts again instead of leaving a hole.
    public func refresh(_ metric: Metric, today: Day, progress: (@Sendable (Double) async -> Void)? = nil) async throws {
        let changes = try await source.changes(to: metric, since: store.anchor(for: metric.id))
        let ranges: [ClosedRange<Day>]
        switch changes.scope {
        case .days(let days): ranges = Self.ranges(widened(days, metric))
        case .everything:
            let first = try await source.firstRecord(of: metric).map { Day($0, in: zones.zone(at: $0)) } ?? today
            // Removes leftovers from before the earliest record. Later days are replaced block by block,
            // so screens are never blank while history loads.
            try await store.replace(metric.id, days: Day(ordinal: min(0, first.ordinal - 1))...first.previous, with: [])
            ranges = stride(from: today, through: min(first, today), by: -Self.block).map { max(first, $0 - (Self.block - 1))...$0 }
        }
        for (i, range) in ranges.enumerated() {
            try Task.checkCancellation()
            try await update(metric, range)
            await progress?(Double(i + 1) / Double(ranges.count))
        }
        try await store.setAnchor(changes.anchor, for: metric.id)
    }

    /// Changes a reading inside this app only.
    public func correct(_ reading: Reading, of metric: Metric, to change: Correction.Change, reason: String, now: Date) async throws {
        try await store.save(Correction(reading: reading.id, metric: reading.metric, change: change, reason: reason, madeOn: now))
        try await update(metric, touchedBy: reading)
    }

    public func undoCorrection(of reading: Reading, of metric: Metric) async throws {
        try await store.removeCorrection(of: reading.id)
        try await update(metric, touchedBy: reading)
    }

    /// Works out again the days that one reading falls on.
    public func update(_ metric: Metric, touchedBy reading: Reading) async throws {
        for range in Self.ranges(widened(days(of: reading), metric)) { try await update(metric, range) }
    }

    public struct Recorded: Hashable, Sendable, Identifiable {
        public var reading: Reading
        public var correction: Correction?
        public var id: UUID { reading.id }
        /// What charts and scores use. Nil when left out.
        public var counted: Double? {
            switch correction?.change { case .leaveOut: nil; case .replace(let value): value; case nil: reading.value }
        }
    }

    /// Single readings with any corrections beside them, newest first.
    public func readings(of metric: Metric, in days: ClosedRange<Day>) async throws -> [Recorded] {
        let corrections = Dictionary(try await store.corrections(for: metric.id).map { ($0.reading, $0) }, uniquingKeysWith: { $1 })
        return try await source.readings(of: metric, in: zones.interval(days)).sorted { $0.start > $1.start }.map { Recorded(reading: $0, correction: corrections[$0.id]) }
    }

    /// Newest first.
    public func nights(in days: ClosedRange<Day>) async throws -> [Night] {
        try await nights(around: zones.interval(days)).filter { days.contains($0.day) }.sorted { $0.day > $1.day }
    }
    /// The pieces of one night, for its stage chart.
    public func stages(of night: Night) async throws -> [SleepSegment] {
        try await source.sleep(in: DateInterval(start: night.fellAsleep, end: night.wokeUp)).filter { $0.source == night.source && $0.stage != .inBed }.sorted { $0.start < $1.start }
    }

    private func days(of reading: Reading) -> Set<Day> {
        let zone = zones.zone(at: reading.start)
        return Set(Day(reading.start, in: zone)...Day(reading.end, in: zone))
    }

    private func update(_ metric: Metric, _ days: ClosedRange<Day>) async throws {
        let span = zones.interval(days)
        var found: [DailySummary]
        switch metric.rule {
        case .night:
            found = summariser.summaries(of: metric, readings: [], nights: try await nights(around: span), zones: zones)
        case .averageAsleep:
            let wide = DateInterval(start: span.start.addingTimeInterval(-Self.nightMargin), end: span.end)
            found = summariser.summaries(of: metric, readings: try await source.readings(of: metric, in: wide),
                                         nights: try await nights(around: span),
                                         corrections: try await store.corrections(for: metric.id), zones: zones)
        case .average, .total:
            let corrections = try await store.corrections(for: metric.id)
            // A source's own totals ignore the owner's choice of device.
            let own = summariser.resolver.preferred.isEmpty ? try await source.totals(of: metric, days: days, zones: zones) : nil
            if let own, corrections.isEmpty {
                found = own
            } else {
                let readings = try await source.readings(of: metric, in: span)
                found = summariser.summaries(of: metric, readings: readings, corrections: corrections, zones: zones)
                if let own {
                    let corrected = Set(corrections.map(\.reading))
                    let ours = readings.filter { corrected.contains($0.id) }.reduce(into: Set<Day>()) { $0.formUnion(self.days(of: $1)) }
                    found = found.filter { ours.contains($0.day) } + own.filter { !ours.contains($0.day) }
                }
            }
        }
        try await store.replace(metric.id, days: days, with: found.filter { days.contains($0.day) })
    }

    private func nights(around span: DateInterval) async throws -> [Night] {
        let wide = DateInterval(start: span.start.addingTimeInterval(-Self.nightMargin), end: span.end.addingTimeInterval(Self.nightMargin))
        return NightBuilder(resolver: summariser.resolver).nights(from: try await source.sleep(in: wide), zones: zones)
    }

    /// A change to one night can move the edges of the nights beside it.
    private func widened(_ days: Set<Day>, _ metric: Metric) -> Set<Day> {
        switch metric.rule {
        case .night, .averageAsleep: Set(days.flatMap { [$0.previous, $0, $0.next] })
        case .total, .average: days
        }
    }

    static func ranges(_ days: Set<Day>) -> [ClosedRange<Day>] {
        days.sorted().reduce(into: []) { ranges, day in
            if let last = ranges.last, last.upperBound.next == day { ranges[ranges.count - 1] = last.lowerBound...day } else { ranges.append(day...day) }
        }
    }
}
