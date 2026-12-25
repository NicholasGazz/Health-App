import Foundation

/// A wellness estimate. docs/phase1/methods.md, section 1, has every source and weak point.
public struct HealthAge: Hashable, Sendable {
    public enum Input: String, Codable, Sendable, CaseIterable {
        case fitness = "Cardio fitness", pulse = "Resting heart rate", sleep = "Sleep", variability = "HRV"
        /// How much of the published effect is counted, because the inputs overlap.
        var kept: Double { switch self { case .fitness: 0.75; case .pulse, .sleep: 0.5; case .variability: 0.25 } }
    }
    public struct Part: Hashable, Sendable {
        public var input: Input
        /// Minus means younger.
        public var years: Double
        public var value: Double
        public var reference: Double
    }
    public struct Improvement: Hashable, Sendable { public var input: Input; public var years: Double }
    public enum Confidence: String, Sendable { case low = "Low confidence", medium = "Medium confidence" }

    public var age: Double
    public var parts: [Part]
    /// Half the width of the 80% likely range.
    public var margin: Double
    public var improvements: [Improvement]
    public var confidence: Confidence
    public var years: Double { parts.reduce(0) { $0 + $1.years } }

    /// Use the same reference date and precision for both ages and the headline.
    public var comparison: String {
        let reference = (age * 10).rounded()
        let difference = (years * 10).rounded()
        return "Estimated age \(ValueFormat.number((reference + difference) / 10, 1)) · Actual age \(ValueFormat.number(reference / 10, 1))"
    }

    // Published effects on the yearly risk of death.
    static let perYear = log(1.10), perMET = log(0.86), per10Beats = log(1.09), perHourShort = log(1.06)
    /// Lowest quarter against the rest carries 1.56 times the risk, and those groups sit 1.69 standard deviations apart.
    static let perHRVStep = log(1.56) / 1.69
    static let deviceError = (fitness: 6.2, pulse: 4.0)

    public static func estimate(age: Double, sex: Sex, fitness: Double, pulse: Double, sleepHours: Double?, variability: Double?) -> HealthAge {
        let book = GuidelineBook.standard.references
        let vo2 = book["vo2max_reference"]!, beats = book["resting_heart_rate_reference"]!, hrv = book["hrv_reference"]!
        let low = vo2.smooth(5, sex: sex, age: age)!, middle = vo2.smooth(50, sex: sex, age: age)!, high = vo2.smooth(95, sex: sex, age: age)!
        let usualPulse = beats.smooth(50, sex: sex, age: age)!

        func fitnessYears(_ v: Double) -> Double { Input.fitness.kept * (min(max(v, low), high) - middle) / 3.5 * perMET / perYear }
        func pulseYears(_ v: Double) -> Double { Input.pulse.kept * (min(max(v, 45), 100) - usualPulse) / 10 * per10Beats / perYear }
        func sleepYears(_ v: Double) -> Double { Input.sleep.kept * max(0, 7 - max(v, 4)) * perHourShort / perYear }

        var parts = [Part(input: .fitness, years: fitnessYears(fitness), value: fitness, reference: middle),
                     Part(input: .pulse, years: pulseYears(pulse), value: pulse, reference: usualPulse)]
        if let sleepHours { parts.append(Part(input: .sleep, years: sleepYears(sleepHours), value: sleepHours, reference: 7)) }
        if let variability, let published = hrvAges(sex), published.contains(age), let q1 = hrv.smooth(25, sex: sex, age: age),
           let q2 = hrv.smooth(50, sex: sex, age: age), let q3 = hrv.smooth(75, sex: sex, age: age) {
            // Capped at the 10th and 90th percentile.
            let step = min(max(log(variability / q2) / (log(q3 / q1) / 1.349), -1.28), 1.28)
            parts.append(Part(input: .variability, years: -Input.variability.kept * step * perHRVStep / perYear, value: variability, reference: q2))
        }

        var better = [Improvement(input: .fitness, years: fitnessYears(fitness + 3.5) - fitnessYears(fitness))]
        if pulse > 60 { better.append(Improvement(input: .pulse, years: pulseYears(max(60, pulse - 5)) - pulseYears(pulse))) }
        if let sleepHours, sleepHours < 7 { better.append(Improvement(input: .sleep, years: sleepYears(min(7, sleepHours + 0.5)) - sleepYears(sleepHours))) }

        let fitnessError = Input.fitness.kept * deviceError.fitness / 3.5 * perMET / perYear
        let pulseError = Input.pulse.kept * deviceError.pulse / 10 * per10Beats / perYear
        return HealthAge(age: age, parts: parts, margin: 1.28 * (fitnessError * fitnessError + pulseError * pulseError).squareRoot(),
                         improvements: better.filter { $0.years < -0.005 }.sorted { $0.years < $1.years }, confidence: parts.count == 4 ? .medium : .low)
    }

    /// Ages that have a published group.
    private static func hrvAges(_ sex: Sex) -> Range<Double>? { sex == .male ? 30..<70 : 18..<70 }

    // MARK: From daily readings

    public struct Readings: Sendable {
        public var fitness, pulse, sleep, variability: DailySeries
        /// Sleep in minutes. Variability is all day, because that is what the published figures describe.
        public init(fitness: DailySeries, pulse: DailySeries, sleep: DailySeries, variability: DailySeries) {
            self.fitness = fitness; self.pulse = pulse; self.sleep = sleep; self.variability = variability
        }
    }
    public enum Result: Hashable, Sendable { case missing([String]), estimate(HealthAge) }

    public static func on(_ day: Day, born: Day?, sex: Sex?, _ readings: Readings) -> Result {
        func recent(_ series: DailySeries, _ days: Int) -> [Double] { series.window(endingOn: day, days: days).compactMap { $0 } }
        let fitness = recent(readings.fitness, 90), pulse = recent(readings.pulse, 28)
        let sleep = recent(readings.sleep, 28), hrv = recent(readings.variability, 60)
        var missing: [String] = []
        if born == nil { missing.append("Date of birth, from Apple Health") }
        if sex == nil { missing.append("Sex, from Apple Health") }
        if fitness.isEmpty { missing.append("A cardio fitness reading from the last 90 days") }
        if pulse.count < 14 { missing.append("Resting heart rate on \(14 - pulse.count) more day\(pulse.count == 13 ? "" : "s")") }
        guard missing.isEmpty, let born, let sex else { return .missing(missing) }
        let age = Double(day.ordinal - born.ordinal) / 365.25
        guard age >= 18 else { return .missing(["An age of 18 or over"]) }
        return .estimate(estimate(age: age, sex: sex, fitness: typical(fitness), pulse: typical(pulse),
                                  sleepHours: sleep.count >= 14 ? typical(sleep) / 60 : nil, variability: hrv.count >= 21 ? typical(hrv) : nil))
    }

    /// One result for each Monday, oldest first. Weeks without enough data are left out.
    public static func history(through day: Day, weeks: Int, born: Day?, sex: Sex?, _ readings: Readings) -> [(day: Day, result: HealthAge)] {
        let monday = day - (day.weekday - 1)
        return (0..<weeks).reversed().compactMap { week in
            if case .estimate(let result) = on(monday - 7 * week, born: born, sex: sex, readings) { (monday - 7 * week, result) } else { nil }
        }
    }
}
