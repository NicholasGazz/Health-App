import Foundation

/// One metric on one day.
public struct DailySummary: Hashable, Codable, Sendable {
    public var metric: MetricID
    public var day: Day
    public var value: Double
    public var low: Double
    public var high: Double
    public var count: Int
    public init(metric: MetricID, day: Day, value: Double, low: Double, high: Double, count: Int) {
        self.metric = metric; self.day = day; self.value = value; self.low = low; self.high = high; self.count = count
    }
}

/// A change the owner made to a reading, in this app only. The original is never altered.
public struct Correction: Hashable, Codable, Sendable {
    public enum Change: Hashable, Codable, Sendable { case leaveOut, replace(Double) }
    public var reading: UUID
    public var metric: MetricID
    public var change: Change
    public var reason: String
    public var madeOn: Date
    public init(reading: UUID, metric: MetricID, change: Change, reason: String, madeOn: Date) {
        self.reading = reading; self.metric = metric; self.change = change; self.reason = reason; self.madeOn = madeOn
    }
}

/// Turns raw readings into one number a day.
public struct Summariser: Sendable {
    public var resolver: OverlapResolver
    public init(resolver: OverlapResolver = OverlapResolver()) { self.resolver = resolver }

    /// Days without readings are left out. They are never zero.
    public func summaries(of metric: Metric, readings: [Reading], nights: [Night] = [], corrections: [Correction] = [],
                          zones: TimeZoneHistory) -> [DailySummary] {
        if case .night(let part) = metric.rule {
            return nights.compactMap { night in
                Self.value(part, of: night).map {
                    DailySummary(metric: metric.id, day: night.day, value: $0, low: $0, high: $0, count: 1)
                }
            }
        }
        let readings = Self.apply(corrections, to: readings)
        var byDay: [Day: [Double]] = [:]
        switch metric.rule {
        case .total:
            for reading in resolver.withoutOverlaps(readings) {
                for (day, share) in Self.shares(of: reading, zones: zones) { byDay[day, default: []].append(reading.value * share) }
            }
            return Self.summaries(metric, byDay) { $0.reduce(0, +) }
        case .average:
            for reading in resolver.withoutCopies(readings) {
                // Overnight readings belong to the morning they end. One that ends exactly at midnight belongs to the day it covers.
                let moment = reading.end > reading.start ? reading.end.addingTimeInterval(-1) : reading.end
                byDay[Day(moment, in: zones.zone(at: moment)), default: []].append(reading.value)
            }
        case .averageAsleep:
            let nights = nights.sorted { $0.fellAsleep < $1.fellAsleep }
            var i = 0
            for reading in resolver.withoutCopies(readings).sorted(by: { $0.start < $1.start }) {
                while i < nights.count, nights[i].wokeUp < reading.start { i += 1 }
                guard i < nights.count else { break }
                if reading.start >= nights[i].fellAsleep { byDay[nights[i].day, default: []].append(reading.value) }
            }
        case .night: break
        }
        return Self.summaries(metric, byDay) { $0.reduce(0, +) / Double($0.count) }
    }

    static func apply(_ corrections: [Correction], to readings: [Reading]) -> [Reading] {
        guard !corrections.isEmpty else { return readings }
        let changes = Dictionary(corrections.map { ($0.reading, $0) }, uniquingKeysWith: { $0.madeOn > $1.madeOn ? $0 : $1 })
        return readings.compactMap { reading in
            switch changes[reading.id]?.change {
            case .leaveOut: return nil
            case .replace(let value):
                var reading = reading
                reading.value = value
                return reading
            case nil: return reading
            }
        }
    }

    private static func summaries(_ metric: Metric, _ byDay: [Day: [Double]], _ combine: ([Double]) -> Double) -> [DailySummary] {
        byDay.map { day, values in
            DailySummary(metric: metric.id, day: day, value: combine(values), low: values.min()!, high: values.max()!, count: values.count)
        }.sorted { $0.day < $1.day }
    }

    /// How much of a reading falls on each day it touches.
    private static func shares(of reading: Reading, zones: TimeZoneHistory) -> [(Day, Double)] {
        let zone = zones.zone(at: reading.start), length = reading.end.timeIntervalSince(reading.start)
        let first = Day(reading.start, in: zone), last = Day(reading.end, in: zone)
        guard first < last, length > 0 else { return [(first, 1)] }
        return (first...last).compactMap { day in
            let part = min(day.next.start(in: zone), reading.end).timeIntervalSince(max(day.start(in: zone), reading.start))
            return part > 0 ? (day, part / length) : nil
        }
    }

    private static func value(_ part: Metric.NightValue, of night: Night) -> Double? {
        switch part {
        case .asleep: night.asleep / 60
        case .awake: night.awake / 60
        case .bedtime: night.bedtime
        case .wakeTime: night.wakeTime
        case .stage(let stage): night.stages[stage].map { $0 / 60 }
        }
    }
}
