import Foundation

/// A calendar day with no time zone. Counting whole days avoids 23 and 25 hour days.
public struct Day: Hashable, Comparable, Codable, Sendable, Strideable, CustomStringConvertible {
    /// Days since 1 January 1970.
    public var ordinal: Int

    public init(ordinal: Int) { self.ordinal = ordinal }

    /// Civil date to day number, after Howard Hinnant's public domain algorithm.
    public init(_ year: Int, _ month: Int, _ day: Int) {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yearOfEra = y - era * 400
        let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        ordinal = era * 146_097 + dayOfEra - 719_468
    }

    public init(_ moment: Date, in zone: TimeZone) {
        let local = moment.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: moment))
        ordinal = Int((local / 86_400).rounded(.down))
    }

    public var parts: (year: Int, month: Int, day: Int) {
        let z = ordinal + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let dayOfEra = z - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let shifted = (5 * dayOfYear + 2) / 153
        let month = shifted < 10 ? shifted + 3 : shifted - 9
        return (yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month, dayOfYear - (153 * shifted + 2) / 5 + 1)
    }

    /// The first moment of the day. Usually midnight, but later where clocks skip midnight.
    public func start(in zone: TimeZone) -> Date {
        let midnight = Double(ordinal) * 86_400
        let before = Date(timeIntervalSince1970: midnight - 86_400)
        let guess = Date(timeIntervalSince1970: midnight - Double(zone.secondsFromGMT(for: before)))
        // A clock change between the two moments moves the answer by the size of the change.
        guard let change = zone.nextDaylightSavingTimeTransition(after: before),
              change <= guess.addingTimeInterval(7200) else { return guess }
        let after = Date(timeIntervalSince1970: midnight - Double(zone.secondsFromGMT(for: change)))
        return [guess, after, change].sorted().first {
            Day($0, in: zone) == self && Day($0.addingTimeInterval(-1), in: zone) < self
        } ?? guess
    }

    /// Monday is 1 and Sunday is 7.
    public var weekday: Int { ((ordinal + 3) % 7 + 7) % 7 + 1 }

    public func startOfWeek(on first: Int) -> Day { self - (weekday - first + 7) % 7 }

    public var next: Day { self + 1 }
    public var previous: Day { self - 1 }
    public static func + (day: Day, count: Int) -> Day { Day(ordinal: day.ordinal + count) }
    public static func - (day: Day, count: Int) -> Day { Day(ordinal: day.ordinal - count) }
    public static func < (a: Day, b: Day) -> Bool { a.ordinal < b.ordinal }
    public func distance(to other: Day) -> Int { other.ordinal - ordinal }
    public func advanced(by n: Int) -> Day { self + n }

    public var description: String {
        let p = parts
        return "\(p.year)-\(p.month < 10 ? "0" : "")\(p.month)-\(p.day < 10 ? "0" : "")\(p.day)"
    }
}

/// Which time zone the phone was in and when, so past days do not move after travel.
public struct TimeZoneHistory: Codable, Equatable, Sendable {
    struct Entry: Codable, Equatable, Sendable { var from: Date; var zone: TimeZone }
    private(set) var entries: [Entry]

    /// The first zone also applies to everything before it.
    public init(_ zone: TimeZone) { entries = [Entry(from: .distantPast, zone: zone)] }

    public mutating func record(_ zone: TimeZone, at moment: Date) {
        guard let last = entries.last, last.zone != zone, moment > last.from else { return }
        entries.append(Entry(from: moment, zone: zone))
    }

    public func zone(at moment: Date) -> TimeZone {
        (entries.last { $0.from <= moment } ?? entries[0]).zone
    }

    /// The zone at the middle of the day.
    public func zone(on day: Day) -> TimeZone {
        zone(at: Date(timeIntervalSince1970: Double(day.ordinal) * 86_400 + 43_200 - Double(entries.last!.zone.secondsFromGMT())))
    }

    /// Splits days into stretches that share a zone.
    public func runs(_ days: ClosedRange<Day>) -> [(days: ClosedRange<Day>, zone: TimeZone)] {
        guard entries.count > 1 else { return [(days, entries[0].zone)] }
        var found: [(days: ClosedRange<Day>, zone: TimeZone)] = []
        for day in days {
            let zone = zone(on: day)
            if let last = found.last, last.zone == zone {
                found[found.count - 1].days = last.days.lowerBound...day
            } else {
                found.append((day...day, zone))
            }
        }
        return found
    }

    /// The exact time covered by these days.
    public func interval(_ days: ClosedRange<Day>) -> DateInterval {
        let start = days.lowerBound.start(in: zone(on: days.lowerBound))
        let end = days.upperBound.next.start(in: zone(on: days.upperBound))
        return DateInterval(start: start, end: max(start, end))
    }
}
