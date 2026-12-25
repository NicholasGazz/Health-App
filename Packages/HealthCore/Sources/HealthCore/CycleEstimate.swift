/// A plain guess at when the next period may start, from the owner's own log. It never estimates fertile days.
/// Healthdirect, October 2024: periods usually come 21 to 35 days apart, counted from first day to first day.
public enum CycleEstimate: Hashable, Sendable {
    case next(ClosedRange<Day>, typical: Int, cycles: Int)
    /// This many more complete cycles.
    case needs(Int)
    case tooVaried

    public static let source = "Healthdirect, October 2024"
    static let fewest = 3, most = 6, usual = 21...35
    /// Judgement: more than this between the shortest and longest is too uneven to guess from.
    static let widest = 9

    public static func from(_ bleeding: [Day], today: Day) -> CycleEstimate {
        var starts: [Day] = [], last: Day?
        for day in Set(bleeding).sorted() where day <= today {
            // Day 1 is the first after a week without any.
            if last.map({ day.ordinal - $0.ordinal > 7 }) ?? true { starts.append(day) }
            last = day
        }
        guard let latest = starts.last, today.ordinal - latest.ordinal <= 60 else { return .needs(fewest) }
        let lengths = zip(starts, starts.dropFirst()).map { $1.ordinal - $0.ordinal }.suffix(most)
        guard lengths.count >= fewest else { return .needs(fewest - lengths.count) }
        let sorted = lengths.sorted(), typical = sorted[sorted.count / 2], spread = sorted.last! - sorted[0]
        guard usual.contains(typical), spread <= widest else { return .tooVaried }
        let margin = max(2, (spread + 1) / 2)
        return .next((latest + (typical - margin))...(latest + (typical + margin)), typical: typical, cycles: lengths.count)
    }
}
