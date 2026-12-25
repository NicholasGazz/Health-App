import Foundation

public struct MetricID: RawRepresentable, Hashable, Codable, Sendable, ExpressibleByStringLiteral {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { rawValue = value }
}

/// The smallest change worth telling someone about.
public enum SmallestChange: Codable, Hashable, Sendable {
    case absolute(Double)
    /// A share of the value before the change, such as 0.15 for 15%.
    case relative(Double)

    public func size(from before: Double) -> Double {
        switch self {
        case .absolute(let size): size
        case .relative(let share): abs(before) * share
        }
    }
}

public struct Metric: Hashable, Sendable, Identifiable {
    /// How a day's readings become one number.
    public enum DailyRule: Hashable, Sendable {
        /// Added up, with overlapping devices counted once.
        case total
        case average
        /// Average of the readings taken between falling asleep and waking.
        case averageAsleep
        case night(NightValue)
    }

    public enum NightValue: Hashable, Sendable {
        case asleep, awake, bedtime, wakeTime, stage(SleepStage)
    }

    public var id: MetricID
    public var name: String
    public var unit: DisplayUnit
    public var rule: DailyRule
    public var smallestChange: SmallestChange

    public init(_ id: MetricID, _ name: String, _ unit: DisplayUnit, _ rule: DailyRule, _ smallestChange: SmallestChange) {
        self.id = id; self.name = name; self.unit = unit; self.rule = rule; self.smallestChange = smallestChange
    }

    /// Today's total is still rising, so trends stop at yesterday.
    public var needsFullDay: Bool { rule == .total }
}

extension Metric {
    // Values from docs/phase1/methods.md.
    public static let sleep = Metric("sleep", "Sleep", .minutes, .night(.asleep), .absolute(20))
    public static let restingHeartRate = Metric("restingHeartRate", "Resting heart rate", .beatsPerMinute, .average, .absolute(3))
    public static let overnightHRV = Metric("overnightHRV", "Overnight HRV", .milliseconds, .averageAsleep, .relative(0.15))
    public static let weight = Metric("weight", "Weight", .kilograms, .average, .relative(0.005))
    public static let steps = Metric("steps", "Steps", .count, .total, .absolute(1000))
    public static let cardioFitness = Metric("cardioFitness", "Cardio fitness", .oxygenUptake, .average, .absolute(2))

    // Judgement, for approval. No published smallest change was found for these.
    public static let bedtime = Metric("bedtime", "Bedtime", .minutes, .night(.bedtime), .absolute(20))
    public static let wakeTime = Metric("wakeTime", "Wake time", .minutes, .night(.wakeTime), .absolute(20))
    public static let timeAwake = Metric("timeAwake", "Time awake", .minutes, .night(.awake), .absolute(10))
    public static let walkingHeartRate = Metric("walkingHeartRate", "Walking heart rate", .beatsPerMinute, .average, .absolute(4))
    public static let respiratoryRate = Metric("respiratoryRate", "Respiratory rate", .breathsPerMinute, .averageAsleep, .absolute(1))
    public static let bodyFat = Metric("bodyFat", "Body fat", .percent, .average, .absolute(1))
    public static let waist = Metric("waist", "Waist", .centimetres, .average, .absolute(2))
    public static let activeEnergy = Metric("activeEnergy", "Active energy", .kilocalories, .total, .absolute(75))
    public static let exercise = Metric("exercise", "Exercise", .minutes, .total, .absolute(10))
    public static let distance = Metric("distance", "Walking and running distance", .kilometres, .total, .absolute(0.7))

    /// The metrics needed for the first usable version.
    public static let all: [Metric] = [
        .sleep, .bedtime, .wakeTime, .timeAwake, .restingHeartRate, .walkingHeartRate, .overnightHRV, .respiratoryRate,
        .cardioFitness, .weight, .bodyFat, .waist, .steps, .distance, .activeEnergy, .exercise,
    ]
    public static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}
