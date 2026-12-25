import Foundation
import Testing
@testable import HealthCore

@Suite struct NightTests {
    func nights(_ segments: [SleepSegment]) -> [Night] {
        NightBuilder().nights(from: segments, zones: TimeZoneHistory(sydney))
    }

    @Test func aNightAcrossMidnightBelongsToTheMorningItEnds() throws {
        let night = try #require(nights([sleep(.core, "2026-06-01 22:30", "2026-06-02 02:00"),
                                         sleep(.awake, "2026-06-02 02:00", "2026-06-02 02:20"),
                                         sleep(.rem, "2026-06-02 02:20", "2026-06-02 06:30")]).first)
        #expect(night.day == Day(2026, 6, 2))
        #expect(night.asleep == 460 * 60)
        #expect(night.awake == 20 * 60)
        #expect(night.stages[.rem] == 250.0 * 60)
        #expect(night.bedtime == -90)
        #expect(night.wakeTime == 390)
    }

    @Test func aBedtimeAfterMidnightIsAPositiveNumber() throws {
        #expect(try #require(nights([sleep(.asleep, "2026-06-02 00:40", "2026-06-02 07:00")]).first).bedtime == 40)
    }

    @Test func sleepAcrossDaylightSavingIsTheTimeActuallySlept() throws {
        // Clocks go forward at 2 am on 4 October, so 11 pm to 7 am is 7 hours, not 8.
        let spring = try #require(nights([sleep(.asleep, "2026-10-03 23:00", "2026-10-04 07:00")]).first)
        #expect(spring.asleep == 7.0 * 3600)
        #expect(spring.bedtime == -60)
        #expect(spring.wakeTime == 420)
        let autumn = try #require(nights([sleep(.asleep, "2026-04-04 23:00", "2026-04-05 07:00")]).first)
        #expect(autumn.asleep == 9 * 3600)
    }

    @Test func twoDevicesDoNotDoubleTheSleep() throws {
        let night = try #require(nights([sleep(.deep, "2026-06-01 23:00", "2026-06-02 01:00"),
                                         sleep(.core, "2026-06-02 01:00", "2026-06-02 06:00"),
                                         sleep(.asleep, "2026-06-01 22:45", "2026-06-02 06:15", from: other)]).first)
        #expect(night.asleep == 7.0 * 3600)
        #expect(night.source == watch)
    }

    @Test func aNapIsKeptApartFromTheNight() throws {
        let found = nights([sleep(.asleep, "2026-06-01 23:00", "2026-06-02 06:00"),
                            sleep(.asleep, "2026-06-02 14:00", "2026-06-02 14:40")])
        #expect(found.count == 1)
        #expect(found.first?.asleep == 7.0 * 3600)
        #expect(found.first?.naps == 40.0 * 60)
    }

    @Test func timeInBedIsNeverCountedAsSleep() {
        #expect(nights([sleep(.inBed, "2026-06-01 22:00", "2026-06-02 07:00", from: phone)]).isEmpty)
    }

    @Test func lyingAwakeBeforeAndAfterIsNotTimeAwakeDuringTheNight() throws {
        let night = try #require(nights([sleep(.awake, "2026-06-01 22:00", "2026-06-01 23:00"),
                                         sleep(.core, "2026-06-01 23:00", "2026-06-02 06:00"),
                                         sleep(.awake, "2026-06-02 06:00", "2026-06-02 06:30")]).first)
        #expect(night.awake == 0)
    }

    @Test func overlappingPiecesFromOneSourceCountOnce() throws {
        #expect(try #require(nights([sleep(.asleep, "2026-06-01 23:00", "2026-06-02 05:00"),
                                     sleep(.asleep, "2026-06-02 04:00", "2026-06-02 06:00")]).first).asleep == 7.0 * 3600)
    }
}
