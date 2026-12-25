import Foundation

/// Points that fall in a straight line from `full` to `none`.
private func points(_ value: Double, full: Double, none: Double, of most: Double) -> Double {
    most * min(max((none - value) / (none - full), 0), 1)
}

/// docs/phase1/methods.md, section 2.
public struct SleepScore: Hashable, Sendable {
    public enum PartName: String, Sendable { case duration = "Duration", regularity = "Regularity", continuity = "Continuity" }
    public struct Part: Hashable, Sendable {
        public var name: PartName
        public var points: Double
        public var most: Double
        public var lost: Double { most - points }
    }
    public var parts: [Part]
    public var asleep: Double
    public var awake: Double
    /// Minutes later than the two-week typical bedtime. Minus is earlier.
    public var bedtimeShift: Double
    public var wakeShift: Double
    public var total: Int { Int(parts.reduce(0) { $0 + $1.points }.rounded()) }

    static let earlierNights = 7

    /// All four series are in minutes.
    public static func on(_ day: Day, asleep: DailySeries, awake: DailySeries, bedtime: DailySeries, wakeTime: DailySeries, age: Int?) -> SleepScore? {
        guard let slept = asleep[day], let up = awake[day], let bed = bedtime[day], let wake = wakeTime[day] else { return nil }
        let beds = bedtime.window(endingOn: day - 1, days: 14).compactMap { $0 }, wakes = wakeTime.window(endingOn: day - 1, days: 14).compactMap { $0 }
        guard beds.count >= earlierNights, wakes.count >= earlierNights else { return nil }
        let bedShift = bed - typical(beds), wakeShift = wake - typical(wakes), most = (age ?? 0) >= 65 ? 480.0 : 540.0
        let duration = slept < 420 ? points(-slept, full: -420, none: -240, of: 45) : points(slept, full: most, none: 720, of: 45)
        return SleepScore(parts: [
            Part(name: .duration, points: duration, most: 45),
            Part(name: .regularity, points: points((abs(bedShift) + abs(wakeShift)) / 2, full: 30, none: 120, of: 35), most: 35),
            Part(name: .continuity, points: points(up, full: 20, none: 90, of: 20), most: 20),
        ], asleep: slept, awake: up, bedtimeShift: bedShift, wakeShift: wakeShift)
    }

    /// Earlier nights still to record before a score can be shown.
    public static func nightsNeeded(_ day: Day, bedtime: DailySeries) -> Int {
        max(0, earlierNights - bedtime.window(endingOn: day - 1, days: 14).compactMap { $0 }.count)
    }
}

/// docs/phase1/methods.md, section 3. Compares today with the owner's own last 28 days.
public struct Readiness: Hashable, Sendable {
    public enum PartName: String, Sendable, CaseIterable {
        case sleep = "Last night’s sleep", pulse = "Resting heart rate", variability = "Overnight HRV", load = "Recent activity"
        public var most: Double { switch self { case .sleep: 35; case .pulse: 30; case .variability: 20; case .load: 15 } }
    }
    public struct Part: Hashable, Sendable {
        public var name: PartName
        public var points: Double
        public var today: Double
        public var usual: Double
        public var lost: Double { name.most - points }
    }
    public var parts: [Part]
    public var missing: [PartName] { PartName.allCases.filter { name in !parts.contains { $0.name == name } } }
    public var total: Int { Int((100 * parts.reduce(0) { $0 + $1.points } / parts.reduce(0) { $0 + $1.name.most }).rounded()) }

    /// Ordinary scatter that costs nothing, and the scatter at which a part has no points left.
    static let (free, spent) = (0.5, 3.5)

    /// Sleep and resting heart rate are needed. If another part is missing, the rest are scaled up to 100.
    public static func on(_ day: Day, sleepScore: Double?, pulse: DailySeries, variability: DailySeries, activeEnergy: DailySeries) -> Readiness? {
        guard let sleepScore, let beats = unusual(pulse, day, Metric.restingHeartRate, badWhenHigh: true) else { return nil }
        var parts = [Part(name: .sleep, points: PartName.sleep.most * sleepScore / 100, today: sleepScore, usual: 100),
                     Part(name: .pulse, points: cost(beats.steps, .pulse), today: beats.today, usual: beats.usual)]
        if let hrv = unusual(variability, day, Metric.overnightHRV, badWhenHigh: false) {
            parts.append(Part(name: .variability, points: cost(hrv.steps, .variability), today: hrv.today, usual: hrv.usual))
        }
        // Today is not finished, so load stops at yesterday.
        let last3 = activeEnergy.window(endingOn: day - 1, days: 3).compactMap { $0 }, before = activeEnergy.window(endingOn: day - 4, days: 28).compactMap { $0 }
        if last3.count >= 2, before.count >= 14, typical(before) > 0 {
            let now = last3.reduce(0, +) / Double(last3.count), usual = typical(before)
            parts.append(Part(name: .load, points: HealthCore.points(now / usual, full: 1.1, none: 2, of: PartName.load.most), today: now, usual: usual))
        }
        return Readiness(parts: parts)
    }

    private static func cost(_ steps: Double, _ name: PartName) -> Double { HealthCore.points(steps, full: free, none: spent, of: name.most) }

    private static func unusual(_ series: DailySeries, _ day: Day, _ metric: Metric, badWhenHigh: Bool) -> (today: Double, usual: Double, steps: Double)? {
        let before = series.window(endingOn: day - 1, days: 28).compactMap { $0 }
        guard let today = series[day], before.count >= 14 else { return nil }
        let usual = typical(before), scatter = max(scatterSize(before.map { $0 - usual }), metric.smallestChange.size(from: usual) / 2)
        return (today, usual, (badWhenHigh ? today - usual : usual - today) / scatter)
    }
}

// MARK: Plain sentences

extension SleepScore {
    public var line: String {
        let start = total >= 85 ? "A strong night." : total >= 70 ? "A solid night." : total >= 50 ? "A mixed night." : "A rough night."
        guard let worst = parts.max(by: { $0.lost < $1.lost }), worst.lost >= 3 else { return start }
        return "\(start) \(worst.name.rawValue) took the most off."
    }
    /// For a small card, such as "Late bedtime cost 6".
    public var shortLine: String {
        guard let worst = parts.max(by: { $0.lost < $1.lost }), worst.lost >= 1 else { return "Full points" }
        let name = switch worst.name {
        case .duration: asleep < 420 ? "Short sleep" : "Long sleep"
        case .regularity: abs(bedtimeShift) >= abs(wakeShift) ? (bedtimeShift > 0 ? "Late bedtime" : "Early bedtime") : (wakeShift > 0 ? "Late wake time" : "Early wake time")
        case .continuity: "Time awake"
        }
        return "\(name) cost \(Int(worst.lost.rounded()))"
    }
    public func detail(_ part: Part) -> String {
        switch part.name {
        case .duration: "\(ValueFormat.duration(asleep).text), full points from 7 h"
        case .regularity:
            abs(bedtimeShift) < 1 ? "Bedtime at your two-week usual" : "Bedtime \(ValueFormat.duration(abs(bedtimeShift)).text) \(bedtimeShift > 0 ? "past" : "before") your two-week usual"
        case .continuity: "\(ValueFormat.duration(awake).text) awake, full points up to 20 min"
        }
    }
}

extension Readiness {
    public var worst: Part? { parts.max { $0.lost < $1.lost }.flatMap { $0.lost >= 2 ? $0 : nil } }
    public var line: String {
        let start = total >= 85 ? "Well placed for a hard day." : total >= 65 ? "Fine for a normal day." : total >= 45 ? "Take it a little easier today." : "A good day to go gently."
        guard let worst else { return start }
        let name = switch worst.name { case .sleep: "Sleep"; case .pulse: "A higher resting heart rate"; case .variability: "Lower overnight HRV"; case .load: "Recent activity" }
        return "\(start) \(name) took the most off."
    }
    public var shortLine: String {
        switch worst?.name { case .sleep: "Sleep pulled it down"; case .pulse: "Resting HR pulled it down"; case .variability: "HRV pulled it down"; case .load: "Recent activity pulled it down"; case nil: "Close to your usual" }
    }
    public func detail(_ part: Part) -> String {
        switch part.name {
        case .sleep: return "Sleep score \(Int(part.today.rounded()))"
        case .pulse: return "\(ValueFormat(.restingHeartRate).text(part.today)), usually \(Int(part.usual.rounded()))"
        case .variability: return "\(ValueFormat(.overnightHRV).text(part.today)), usually \(Int(part.usual.rounded()))"
        case .load:
            let ratio = part.today / part.usual
            return ratio > 1.5 ? "Well above your last 4 weeks" : ratio > 1.1 ? "A little above your last 4 weeks" : ratio >= 0.9 ? "Close to your last 4 weeks" : "Below your last 4 weeks"
        }
    }
}
