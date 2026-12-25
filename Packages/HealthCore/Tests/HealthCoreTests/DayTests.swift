import Foundation
import Testing
@testable import HealthCore

@Suite struct DayTests {
    @Test func countsCalendarDaysNotHours() {
        #expect(Day(2024, 3, 1).ordinal - Day(2024, 2, 28).ordinal == 2)
        #expect(Day(2026, 3, 1).ordinal - Day(2026, 2, 28).ordinal == 1)
        #expect(Day(1970, 1, 1).ordinal == 0)
    }

    @Test func readsBackYearMonthAndDay() {
        for ordinal in stride(from: -800, to: 40_000, by: 37) {
            let parts = Day(ordinal: ordinal).parts
            #expect(Day(parts.year, parts.month, parts.day).ordinal == ordinal)
        }
    }

    @Test func aMomentBelongsToTheLocalDay() {
        let moment = at("2026-12-25 00:30", sydney)
        #expect(Day(moment, in: sydney) == Day(2026, 12, 25))
        #expect(Day(moment, in: perth) == Day(2026, 12, 24))
    }

    @Test func daylightSavingDaysAre23And25HoursLong() {
        func hours(_ d: Day) -> Double { d.next.start(in: sydney).timeIntervalSince(d.start(in: sydney)) / 3600 }
        #expect(hours(Day(2026, 10, 4)) == 23)
        #expect(hours(Day(2026, 4, 5)) == 25)
        #expect(hours(Day(2026, 7, 1)) == 24)
    }

    @Test func startsLateWhereMidnightIsSkipped() {
        let santiago = TimeZone(identifier: "America/Santiago")!
        for ordinal in Day(2025, 1, 1).ordinal...Day(2026, 12, 31).ordinal {
            let day = Day(ordinal: ordinal), start = day.start(in: santiago)
            #expect(Day(start, in: santiago) == day)
            #expect(Day(start.addingTimeInterval(-1), in: santiago) == day.previous)
        }
    }

    @Test func knowsTheWeekday() {
        #expect(Day(2026, 12, 25).weekday == 5) // Friday, where Monday is 1
        #expect(Day(2026, 12, 27).weekday == 7)
        #expect(Day(2026, 12, 25).startOfWeek(on: 1) == Day(2026, 12, 21))
        #expect(Day(2026, 12, 25).startOfWeek(on: 7) == Day(2026, 12, 20))
    }

    @Test func remembersWhichTimeZoneAppliedWhen() {
        var zones = TimeZoneHistory(sydney)
        zones.record(perth, at: at("2026-06-10 12:00"))
        zones.record(perth, at: at("2026-06-11 12:00"))
        zones.record(sydney, at: at("2026-06-20 12:00"))
        #expect(zones.zone(at: at("2020-01-01 12:00")) == sydney)
        #expect(zones.zone(at: at("2026-06-15 12:00")) == perth)
        #expect(zones.zone(at: at("2026-07-01 12:00")) == sydney)
        let runs = zones.runs(Day(2026, 6, 1)...Day(2026, 6, 30))
        #expect(runs.map(\.zone) == [sydney, perth, sydney])
        #expect(runs.map(\.days.count).reduce(0, +) == 30)
    }
}
