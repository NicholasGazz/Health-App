import Foundation
import Testing
@testable import HealthCore

@Suite struct SummaryTests {
    let summariser = Summariser()
    let zones = TimeZoneHistory(sydney)

    func daily(_ metric: Metric, _ readings: [Reading], nights: [Night] = [], corrections: [Correction] = []) -> [DailySummary] {
        summariser.summaries(of: metric, readings: readings, nights: nights, corrections: corrections, zones: zones)
    }

    @Test func aWalkAcrossMidnightIsSharedBetweenTheDays() {
        let days = daily(.steps, [reading(.steps, 600, "2026-06-01 23:40", "2026-06-02 00:40")])
        #expect(days.map(\.day) == [Day(2026, 6, 1), Day(2026, 6, 2)])
        #expect(zip(days.map(\.value), [200.0, 400.0]).allSatisfy { abs($0 - $1) < 1e-6 })
    }

    @Test func totalsCountTheWatchAndPhoneOnce() {
        let days = daily(.steps, [reading(.steps, 1000, "2026-06-01 08:00", "2026-06-01 09:00", from: watch),
                                  reading(.steps, 900, "2026-06-01 08:00", "2026-06-01 09:00", from: phone)])
        #expect(days.map(\.value) == [1000])
    }

    @Test func averagesKeepTheLowestAndHighest() throws {
        let day = try #require(daily(.walkingHeartRate, [reading(.walkingHeartRate, 90, "2026-06-01 08:00"),
                                                         reading(.walkingHeartRate, 100, "2026-06-01 12:00"),
                                                         reading(.walkingHeartRate, 110, "2026-06-01 18:00")]).first)
        #expect((day.value, day.low, day.high, day.count) == (100, 90, 110, 3))
    }

    @Test func aDayWithNoReadingsHasNoSummaryAndIsNeverZero() {
        #expect(daily(.steps, []).isEmpty)
        #expect(daily(.steps, [reading(.steps, 5, "2026-06-01 08:00"), reading(.steps, 5, "2026-06-03 08:00")]).count == 2)
    }

    @Test func allDayHRVIncludesWakingAndSleepingReadingsByCalendarDay() {
        let days = daily(.allDayHRV, [reading(.allDayHRV, 40, "2026-06-01 23:30"),
                                      reading(.allDayHRV, 50, "2026-06-02 05:00"),
                                      reading(.allDayHRV, 90, "2026-06-02 09:00")])
        #expect(days.map(\.value) == [40, 70])
        #expect(days.map(\.day) == [Day(2026, 6, 1), Day(2026, 6, 2)])
    }

    @Test func overnightHRVUsesOnlyReadingsTakenAsleep() {
        let nights = NightBuilder().nights(from: [sleep(.asleep, "2026-06-01 23:00", "2026-06-02 06:00")], zones: zones)
        let days = daily(.overnightHRV, [reading(.overnightHRV, 90, "2026-06-01 21:00"),
                                         reading(.overnightHRV, 40, "2026-06-01 23:30"),
                                         reading(.overnightHRV, 50, "2026-06-02 05:00"),
                                         reading(.overnightHRV, 90, "2026-06-02 09:00")], nights: nights)
        #expect(days.map(\.value) == [45])
        #expect(days.map(\.day) == [Day(2026, 6, 2)])
    }

    @Test func nightValuesAreInMinutes() {
        let nights = NightBuilder().nights(from: [sleep(.core, "2026-06-01 23:00", "2026-06-02 02:00"),
                                                  sleep(.rem, "2026-06-02 02:15", "2026-06-02 06:00")], zones: zones)
        #expect(daily(.sleep, [], nights: nights).map(\.value) == [405])
        #expect(daily(.timeAwake, [], nights: nights).map(\.value) == [15])
        #expect(daily(.bedtime, [], nights: nights).map(\.value) == [-60])
    }

    @Test func aCorrectionChangesTheResultAndCanBeUndone() {
        let typo = reading(.weight, 872, "2026-06-01 07:00"), fine = reading(.weight, 87, "2026-06-01 19:00")
        let fix = Correction(reading: typo.id, metric: typo.metric, change: .replace(87.2), reason: "Typing mistake", madeOn: at("2026-06-02 08:00"))
        #expect(daily(.weight, [typo, fine], corrections: [fix]).map(\.value) == [87.1])
        let hide = Correction(reading: typo.id, metric: typo.metric, change: .leaveOut, reason: "", madeOn: at("2026-06-02 08:00"))
        #expect(daily(.weight, [typo, fine], corrections: [hide]).map(\.value) == [87])
        #expect(daily(.weight, [typo, fine]).map(\.value) == [479.5])
    }

    @Test func aDayWhereEverythingIsLeftOutHasNoSummary() {
        let only = reading(.weight, 872, "2026-06-01 07:00")
        #expect(daily(.weight, [only], corrections: [Correction(reading: only.id, metric: only.metric, change: .leaveOut, reason: "", madeOn: .now)]).isEmpty)
    }
}
