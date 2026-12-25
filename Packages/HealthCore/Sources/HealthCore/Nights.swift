import Foundation

public struct Night: Hashable, Codable, Sendable {
    /// The day the sleep ended.
    public var day: Day
    public var fellAsleep: Date
    public var wokeUp: Date
    /// Clock time in minutes after midnight on the day it ended. Before midnight is negative.
    public var bedtime: Double
    public var wakeTime: Double
    /// Seconds.
    public var asleep: Double
    public var awake: Double
    public var naps: Double
    public var stages: [SleepStage: Double]
    public var source: Source
}

/// Turns separate sleep records into nights.
public struct NightBuilder: Sendable {
    /// A longer time awake than this starts a new sleep.
    static let longestBreak: TimeInterval = 3 * 3600
    public var resolver: OverlapResolver
    public init(resolver: OverlapResolver = OverlapResolver()) { self.resolver = resolver }

    public func nights(from segments: [SleepSegment], zones: TimeZoneHistory) -> [Night] {
        let asleep = segments.filter { $0.stage.isAsleep && $0.end > $0.start }.sorted { $0.start < $1.start }
        var groups: [[SleepSegment]] = [], groupEnd = Date.distantPast
        for segment in asleep {
            if segment.start.timeIntervalSince(groupEnd) > Self.longestBreak { groups.append([]) }
            groups[groups.count - 1].append(segment)
            groupEnd = groups.last!.count == 1 ? segment.end : max(groupEnd, segment.end)
        }
        let sleeps = groups.map { sleep(from: $0, zones: zones) }
        return Dictionary(grouping: sleeps, by: \.day).values.map { sameDay in
            var main = sameDay.max { $0.asleep < $1.asleep }!
            main.naps = sameDay.reduce(0) { $0 + $1.asleep } - main.asleep
            return main
        }.sorted { $0.day < $1.day }
    }

    /// One device describes the whole sleep, because two devices rarely agree on when stages changed.
    private func sleep(from group: [SleepSegment], zones: TimeZoneHistory) -> Night {
        let bySource = Dictionary(grouping: group, by: \.source)
        let ranked = resolver.ranked(bySource.keys)
        let source = ranked.first { resolver.preferred.contains($0.id) }
            ?? ranked.first { bySource[$0]!.contains { $0.stage != .asleep } }
            ?? ranked[0]
        let own = bySource[source]!
        func seconds(_ part: [SleepSegment]) -> Double {
            merged(part.map { DateInterval(start: $0.start, end: $0.end) }).reduce(0) { $0 + $1.duration }
        }
        let start = own.map(\.start).min()!, end = own.map(\.end).max()!, asleep = seconds(own)
        let zone = zones.zone(at: end), day = Day(end, in: zone)
        func clock(_ moment: Date) -> Double {
            let local = moment.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: moment))
            return ((local - Double(day.ordinal) * 86_400) / 60).rounded()
        }
        return Night(day: day, fellAsleep: start, wokeUp: end, bedtime: clock(start), wakeTime: clock(end),
                     asleep: asleep, awake: end.timeIntervalSince(start) - asleep, naps: 0,
                     stages: Dictionary(grouping: own, by: \.stage).mapValues(seconds), source: source)
    }
}
