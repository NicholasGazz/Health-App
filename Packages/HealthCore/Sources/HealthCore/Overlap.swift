import Foundation

/// Joins spans that touch or overlap. Returned in time order.
func merged(_ spans: [DateInterval]) -> [DateInterval] {
    var result: [DateInterval] = []
    for span in spans.sorted(by: { $0.start < $1.start }) {
        if let last = result.last, span.start <= last.end {
            result[result.count - 1].end = max(last.end, span.end)
        } else {
            result.append(span)
        }
    }
    return result
}

/// Decides which source counts when several devices recorded the same time.
public struct OverlapResolver: Sendable {
    /// Source ids the owner put first, most trusted first. The rest follow as watch, phone, app, typed in.
    public var preferred: [String]
    public init(preferred: [String] = []) { self.preferred = preferred }

    /// Most trusted first.
    func ranked<S: Sequence<Source>>(_ sources: S) -> [Source] {
        Set(sources).sorted { a, b in
            let x = preferred.firstIndex(of: a.id) ?? .max, y = preferred.firstIndex(of: b.id) ?? .max
            return (x, a.kind.rawValue, a.id) < (y, b.kind.rawValue, b.id)
        }
    }

    /// For running totals such as steps. Time already covered by a more trusted source is removed
    /// from the others, which keep their share for the remaining time.
    public func withoutOverlaps(_ readings: [Reading]) -> [Reading] {
        let bySource = Dictionary(grouping: readings, by: \.source)
        guard bySource.count > 1 else { return readings }
        var covered: [DateInterval] = [], kept: [Reading] = []
        for source in ranked(bySource.keys) {
            let own = bySource[source]!.sorted { $0.start < $1.start }
            var first = 0
            for var reading in own {
                while first < covered.count, covered[first].end <= reading.start { first += 1 }
                let length = reading.end.timeIntervalSince(reading.start)
                var hidden = 0.0, i = first
                while i < covered.count, covered[i].start < reading.end || (length == 0 && covered[i].start <= reading.start) {
                    hidden += max(0, min(covered[i].end, reading.end).timeIntervalSince(max(covered[i].start, reading.start)))
                    if length == 0 { hidden = .infinity }
                    i += 1
                }
                let share = length > 0 ? 1 - hidden / length : (hidden > 0 ? 0 : 1)
                guard share > 1e-9 else { continue }
                reading.value *= share
                kept.append(reading)
            }
            covered = merged(covered + own.map { DateInterval(start: $0.start, end: $0.end) })
        }
        return kept
    }

    /// For single measurements such as weight. Another app often writes the same reading again.
    public func withoutCopies(_ readings: [Reading]) -> [Reading] {
        struct Key: Hashable { var second: Int; var value: Int }
        let order = Dictionary(uniqueKeysWithValues: ranked(readings.map(\.source)).enumerated().map { ($1, $0) })
        var best: [Key: Int] = [:], kept: [Reading?] = []
        for reading in readings {
            let key = Key(second: Int(reading.start.timeIntervalSince1970.rounded()), value: Int((reading.value * 1000).rounded()))
            if let i = best[key], let existing = kept[i], existing.source != reading.source {
                if order[reading.source]! < order[existing.source]! { kept[i] = reading }
            } else {
                best[key] = kept.count
                kept.append(reading)
            }
        }
        return kept.compactMap { $0 }
    }
}
