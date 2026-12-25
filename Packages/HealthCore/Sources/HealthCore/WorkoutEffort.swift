import Foundation

/// How hard a workout was, from heart rate. Only moderate has published edges in the source, so the rest is above or below it.
/// Better Health Channel, Victorian Department of Health, reviewed 5 July 2024: 50 to 70% of maximum, which is estimated as 220 minus age.
public struct WorkoutEffort: Hashable, Sendable {
    public enum Band: String, CaseIterable, Sendable { case below = "Below moderate", moderate = "Moderate", above = "Above moderate" }
    public static let source = "Better Health Channel, July 2024"
    /// A watch reads every few seconds in a workout. A longer gap is missing data.
    static let longest = 2.0

    public var maximum: Double
    public var minutes: [Band: Double]
    public var moderate: ClosedRange<Double> { (maximum * 0.5).rounded()...(maximum * 0.7).rounded() }

    public init?(_ readings: [Reading], from start: Date, to end: Date, age: Int?) {
        guard let age, (10...100).contains(age) else { return nil }
        maximum = Double(220 - age)
        minutes = [:]
        let during = readings.filter { $0.start >= start && $0.start < end }.sorted { $0.start < $1.start }
        guard !during.isEmpty else { return nil }
        for (i, reading) in during.enumerated() {
            let next = i + 1 < during.count ? during[i + 1].start : end
            let band: Band = reading.value < moderate.lowerBound ? .below : reading.value <= moderate.upperBound ? .moderate : .above
            minutes[band, default: 0] += min(next.timeIntervalSince(reading.start) / 60, Self.longest)
        }
    }
}
