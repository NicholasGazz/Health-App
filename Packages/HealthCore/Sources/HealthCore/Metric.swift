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

/// Apple Health's name for a metric.
public enum AppleType: Hashable, Sendable {
    /// `unit` is in Apple's own unit notation. Stored value = Apple's value x scale.
    case quantity(String, unit: String, scale: Double = 1)
    case category(String, Counting)
    case sleep

    public enum Counting: Hashable, Sendable { case times, minutes }
}

extension AppleType {
    /// Such as HKQuantityTypeIdentifierStepCount.
    public var identifier: String {
        let (prefix, name) = switch self {
        case .quantity(let name, _, _): ("HKQuantityTypeIdentifier", name)
        case .category(let name, _): ("HKCategoryTypeIdentifier", name)
        case .sleep: ("HKCategoryTypeIdentifier", "sleepAnalysis")
        }
        return prefix + (name.hasPrefix("vo2") ? "VO2" + name.dropFirst(3) : name.prefix(1).uppercased() + name.dropFirst())
    }
    /// False for entries that say a symptom was absent or a stand hour was missed.
    public static func happened(_ name: String, value: Int) -> Bool {
        switch name {
        case "menstrualFlow": value != 5
        case "mindfulSession", "handwashingEvent", "toothbrushingEvent", "intermenstrualBleeding": true
        default: value != 1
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

    public enum Category: String, Codable, Sendable, CaseIterable, Identifiable {
        case activity = "Activity", body = "Body measurements", cycle = "Cycle tracking", hearing = "Hearing", heart = "Heart",
             lab = "Lab and tests", wellbeing = "Mental wellbeing", mobility = "Mobility", nutrition = "Nutrition",
             respiratory = "Respiratory", sleep = "Sleep", symptoms = "Symptoms", vitals = "Vitals", wheelchair = "Wheelchair", other = "Other"
        public var id: String { rawValue }
        /// Out of the way until the owner turns them on.
        public static let hiddenAtFirst: Set<Category> = [.cycle, .wheelchair]
    }

    public var id: MetricID
    public var name: String
    /// For small cards.
    public var shortName: String
    public var unit: DisplayUnit
    public var rule: DailyRule
    public var smallestChange: SmallestChange
    public var category: Category
    public var decimals: Int
    /// An SF Symbol.
    public var symbol: String
    public var apple: AppleType?
    /// Apple does not let other apps save this type.
    public var readOnly: Bool
    /// The first iOS that has this type, when it is newer than the app's own minimum.
    public var needsOS: Double?
    /// Shown together, such as the two blood pressure numbers.
    public var pairedWith: MetricID?

    public init(_ id: MetricID, _ name: String, _ unit: DisplayUnit, _ rule: DailyRule, _ smallestChange: SmallestChange,
                in category: Category = .other, short: String? = nil, decimals: Int = 0, symbol: String = "waveform.path.ecg",
                apple: AppleType? = nil, readOnly: Bool = false, needsOS: Double? = nil, pairedWith: MetricID? = nil) {
        self.id = id; self.name = name; self.unit = unit; self.rule = rule; self.smallestChange = smallestChange
        self.category = category; shortName = short ?? name; self.decimals = decimals; self.symbol = symbol
        self.apple = apple; self.readOnly = readOnly; self.needsOS = needsOS; self.pairedWith = pairedWith
    }

    /// Today's total is still rising, so trends stop at yesterday.
    public var needsFullDay: Bool { rule == .total }
}
