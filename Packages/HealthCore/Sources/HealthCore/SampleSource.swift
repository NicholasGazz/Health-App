import Foundation

/// An invented person, so every screen can be reviewed without real health data.
public struct SampleSource: HealthSource {
    public let name = "Sample data"
    public let today: Day
    let zone: TimeZone
    let first: Day

    static let watch = Source(id: "sample.watch", name: "Sample watch", kind: .watch)
    static let phone = Source(id: "sample.phone", name: "Sample phone", kind: .phone)
    static let scale = Source(id: "sample.scale", name: "Sample scale", kind: .app)
    static let tape = Source(id: "sample.typed", name: "Typed in", kind: .typedIn)

    public init(today: Day, zone: TimeZone, years: Int = 6) {
        self.today = today; self.zone = zone; first = today - years * 365
    }

    public func requestAccess(to metrics: [Metric]) async throws {}
    public func firstRecord(of metric: Metric) async throws -> Date? { first.start(in: zone) }

    public func changes(to metric: Metric, since anchor: Data?) async throws -> Changes {
        let now = Data("\(today.ordinal)".utf8)
        guard let anchor, let last = Int(String(decoding: anchor, as: UTF8.self)), last <= today.ordinal else {
            return Changes(scope: .everything, anchor: now)
        }
        return Changes(scope: .days(last == today.ordinal ? [] : Set(Day(ordinal: last)...today)), anchor: now)
    }

    public func readings(of metric: Metric, in span: DateInterval) async throws -> [Reading] {
        days(touching: span).flatMap { readings(of: metric, on: $0) }.filter { $0.end >= span.start && $0.start <= span.end }
    }

    public func sleep(in span: DateInterval) async throws -> [SleepSegment] {
        days(touching: span).flatMap(night).filter { $0.end > span.start && $0.start < span.end }
    }

    // MARK: Making it up

    private func days(touching span: DateInterval) -> [Day] {
        let from = max(first, Day(span.start, in: zone).previous), to = min(today, Day(span.end, in: zone).next)
        return from <= to ? Array(from...to) : []
    }

    private func random(_ name: String, _ day: Day) -> SeededRandom {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in "\(name) \(day.ordinal)".utf8 { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01B3 }
        return SeededRandom(hash)
    }

    /// 1 in the middle of summer and -1 in the middle of winter.
    private func season(_ day: Day) -> Double { cos(2 * .pi * Double(day.ordinal - Day(2020, 1, 15).ordinal) / 365.25) }

    private func night(ending day: Day) -> [SleepSegment] {
        var r = random("night", day)
        guard r.fraction() > 0.08 else { return [] }
        let weekend = day.weekday >= 6, lately = today.ordinal - day.ordinal < 14
        let start = day.start(in: zone).addingTimeInterval(60 * r.normal(weekend ? 10 : -45, 25))
        var left = min(max(r.normal(weekend ? 460 : 435, 38) - (lately ? 40 : 0), 240), 600)
        var now = start, segments: [SleepSegment] = []
        func add(_ stage: SleepStage, _ minutes: Double) {
            let length = max(1, minutes.rounded()) * 60
            segments.append(SleepSegment(stage: stage, start: now, end: now.addingTimeInterval(length), source: Self.watch))
            now.addTimeInterval(length)
        }
        var cycle = 0.0
        while left > 1 {
            let length = min(left, r.normal(92, 8)), deep = max(0.02, 0.32 - 0.09 * cycle), rem = min(0.4, 0.08 + 0.08 * cycle)
            add(.core, length * (1 - deep - rem)); add(.deep, length * deep); add(.rem, length * rem)
            left -= length; cycle += 1
            if left > 1 { add(.awake, abs(r.normal(4, 3)) + 1) }
        }
        return segments
    }

    private func readings(of metric: Metric, on day: Day) -> [Reading] {
        var r = random(metric.id.rawValue, day)
        let midnight = day.start(in: zone), age = Double(today.ordinal - day.ordinal)
        func make(_ value: Double, _ hour: Double, _ length: Double = 0, _ source: Source = Self.watch, _ r: inout SeededRandom) -> Reading {
            let bytes = (r.next(), r.next())
            let id = withUnsafeBytes(of: bytes) { UUID(uuid: $0.load(as: uuid_t.self)) }
            let start = midnight.addingTimeInterval(hour * 3600)
            return Reading(id: id, metric: metric.id, value: value, start: start, end: start.addingTimeInterval(length * 3600), source: source)
        }
        func one(_ value: Double, _ hour: Double, _ source: Source = Self.watch) -> [Reading] {
            [make((value * 10).rounded() / 10, hour, 0, source, &r)]
        }
        func spread(over hours: ClosedRange<Int>, total: Double, alsoOnPhone: Bool = false) -> [Reading] {
            let shares = hours.map { _ in r.fraction() * r.fraction() + 0.02 }, sum = shares.reduce(0, +)
            // Today is only part way through.
            return zip(hours, shares).filter { day < today || $0.0 < 14 }.flatMap { hour, share -> [Reading] in
                let value = total * share / sum
                return [make(value, Double(hour), 1, Self.watch, &r)] + (alsoOnPhone ? [make(value * 0.93, Double(hour), 1, Self.phone, &r)] : [])
            }
        }
        // How active the day was, shared by the activity metrics so that they agree.
        var shared = random("activity", day)
        let active = max(0.15, shared.normal(1 + 0.08 * season(day) + (day.weekday == 6 ? 0.2 : 0), 0.28))
        let worn = shared.fraction() > 0.06

        switch metric.id {
        case Metric.steps.id: return worn ? spread(over: 7...21, total: 7600 * active, alsoOnPhone: true) : []
        case Metric.distance.id: return worn ? spread(over: 7...21, total: 5.4 * active) : []
        case Metric.activeEnergy.id: return worn ? spread(over: 7...21, total: 480 * active) : []
        case Metric.exercise.id: return worn ? spread(over: 7...21, total: max(0, 32 * active + r.normal(0, 8))) : []
        case Metric.restingHeartRate.id: return worn ? one(r.normal(61 - 1.2 * season(day) + min(age / 900, 2), 1.9), 9) : []
        case Metric.walkingHeartRate.id: return worn ? one(r.normal(97, 4), 18) : []
        case Metric.overnightHRV.id:
            let level = r.normal(44, 5)
            return worn ? [1.5, 3, 4.5, 11, 16].map { make(max(18, r.normal(level, 5)), $0, 0, Self.watch, &r) } : []
        case Metric.respiratoryRate.id:
            let level = r.normal(14.8, 0.4)
            return worn ? [1, 2, 3, 4, 5].map { make(r.normal(level, 0.2), Double($0), 0, Self.watch, &r) } : []
        case Metric.cardioFitness.id: return r.fraction() < 0.2 ? one(r.normal(41.8 - min(age / 500, 2.5), 0.6), 18) : []
        case Metric.weight.id: return r.fraction() < 0.75 ? one(r.normal(78 + 0.7 * sin(age / 140), 0.35), 7, Self.scale) : []
        case Metric.bodyFat.id: return r.fraction() < 0.75 ? one(r.normal(19.8, 0.6), 7, Self.scale) : []
        case Metric.waist.id: return day.ordinal % 14 == 0 ? one(r.normal(86, 0.7), 7.2, Self.tape) : []
        default: return []
        }
    }
}
