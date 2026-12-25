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

    /// An invented birthday that keeps the invented person at 42.
    public func profile() async throws -> Profile { Profile(born: Day(today.parts.year - 42, 1, 1), sex: .male) }

    public func records(_ kind: RecordKind, in span: DateInterval) async throws -> [HealthRecord] {
        guard kind == .workouts else { return [] }
        return days(touching: span).reversed().compactMap(workout)
    }

    private func workout(on day: Day) -> HealthRecord? {
        var r = random("workout", day)
        let choice: (title: String, minutes: Double, burn: Double, strength: Bool)? = switch day.weekday {
        case 2: ("Lower body strength", 47, 6.2, true)
        case 4: ("Outdoor walk", 38, 4.8, false)
        case 5: ("Upper body strength", 52, 6.1, true)
        case 7: r.fraction() < 0.5 ? ("Outdoor walk", 55, 4.7, false) : nil
        default: nil
        }
        guard let choice, r.fraction() > 0.12 else { return nil }
        let minutes = max(15, r.normal(choice.minutes, 6)).rounded(), start = day.start(in: zone).addingTimeInterval(17.2 * 3600)
        var facts = [HealthRecord.Fact("Duration", "\(Int(minutes)) min"), .init("Active energy", "\(Int(minutes * choice.burn)) kcal"),
                     .init("Average heart rate", "\(Int(r.normal(choice.strength ? 112 : 104, 5))) bpm")]
        if !choice.strength { facts.append(.init("Distance", String(format: "%.1f km", minutes * 0.083))) }
        return HealthRecord(id: UUID(uuid: identity(&r)), kind: .workouts, title: choice.title, start: start, end: start.addingTimeInterval(minutes * 60),
                            facts: facts, source: "Sample watch", isStrength: choice.strength)
    }

    // MARK: Making it up

    private func identity(_ r: inout SeededRandom) -> uuid_t {
        let bytes = (r.next(), r.next())
        return withUnsafeBytes(of: bytes) { $0.load(as: uuid_t.self) }
    }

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
            let id = UUID(uuid: identity(&r))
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
        case Metric.height.id: return day == first ? one(178, 9, Self.tape) : []
        case Metric.leanMass.id: return r.fraction() < 0.75 ? one(r.normal(62.4, 0.4), 7, Self.scale) : []
        case Metric.allDayHRV.id:
            let level = r.normal(42, 4)
            return worn ? [2, 8, 13, 20].map { make(max(18, r.normal(level, 6)), $0, 0, Self.watch, &r) } : []
        case Metric.heartRate.id:
            guard worn else { return [] }
            let hourly = (0..<24).map { h in make(r.normal(h < 6 ? 58 : h == 17 ? 104 : 74, 6).rounded(), Double(h), 0, Self.watch, &r) }
            guard let workout = workout(on: day) else { return hourly }
            let begins = workout.start.timeIntervalSince(midnight) / 3600
            return hourly + (0..<Int(workout.minutes)).map { m in make(r.normal(workout.isStrength ? 112 : 104, 9).rounded(), begins + Double(m) / 60, 0, Self.watch, &r) }
        case Metric.heartRateRecovery.id: return [2, 5].contains(day.weekday) ? one(r.normal(24, 3).rounded(), 18.5) : []
        case Metric.systolic.id, Metric.diastolic.id:
            // The same mornings for both numbers.
            guard day.ordinal % 5 == 0 else { return [] }
            return one((metric.id == Metric.systolic.id ? r.normal(124, 5) : r.normal(79, 3)).rounded(), 7.5, Self.tape)
        case Metric.wristTemperature.id: return worn ? [make(r.normal(35.6, 0.15), 0.5, 5, Self.watch, &r)] : []
        case Metric.bloodOxygen.id: return worn ? [2, 4, 14].map { make(min(100, r.normal(97, 0.8)).rounded(), $0, 0, Self.watch, &r) } : []
        case Metric.breathingDisturbances.id: return worn ? [make(max(0, r.normal(3, 1)), 0.5, 5, Self.watch, &r)] : []
        case Metric.restingEnergy.id: return worn ? spread(over: 0...23, total: r.normal(1720, 25)) : []
        case Metric.flights.id: return worn ? spread(over: 7...21, total: 7 * active).map { var f = $0; f.value = f.value.rounded(); return f } : []
        case Metric.standHours.id: return worn ? (7...21).filter { $0 < 14 || day < today }.filter { _ in r.fraction() < 0.75 }.map { make(1, Double($0), 1, Self.watch, &r) } : []
        case Metric.daylight.id: return worn ? spread(over: 8...17, total: max(5, r.normal(62 + 20 * season(day), 25))) : []
        case Metric.walkingSpeed.id: return worn ? one(r.normal(4.8, 0.2), 12, Self.phone) : []
        case Metric.stepLength.id: return worn ? one(r.normal(73, 1.5), 12, Self.phone) : []
        case Metric.walkingSteadiness.id: return day.weekday == 7 ? one(r.normal(88, 2), 12, Self.phone) : []
        case Metric.headphoneSound.id: return r.fraction() < 0.7 ? one(r.normal(71, 5), 8.5, Self.phone) : []
        case Metric.environmentSound.id: return worn ? one(r.normal(64, 5), 13) : []
        case Metric.water.id: return r.fraction() < 0.8 ? spread(over: 7...20, total: max(400, r.normal(1800, 350))) : []
        case Metric.caffeine.id: return r.fraction() < 0.9 ? [make((95 * (r.fraction() * 2 + 0.5)).rounded(), 7.7, 0, Self.tape, &r)] : []
        case Metric.fibre.id: return r.fraction() < 0.7 ? one(max(8, r.normal(26, 6)).rounded(), 19, Self.tape) : []
        case Metric.protein.id: return r.fraction() < 0.7 ? one(max(40, r.normal(112, 18)).rounded(), 19, Self.tape) : []
        case Metric.mindfulMinutes.id: return r.fraction() < 0.3 ? one(10, 21, Self.phone) : []
        case Metric.headache.id: return r.fraction() < 0.04 ? one(1, 15, Self.tape) : []
        default: return []
        }
    }
}
