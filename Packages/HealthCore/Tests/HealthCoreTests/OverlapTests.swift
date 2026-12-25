import Testing
@testable import HealthCore

@Suite struct OverlapTests {
    let resolver = OverlapResolver()

    func total(_ readings: [Reading]) -> Double { resolver.withoutOverlaps(readings).reduce(0) { $0 + $1.value } }

    @Test func phoneAndWatchStepsForTheSameWalkCountOnce() {
        #expect(total([reading(.steps, 1000, "2026-06-01 08:00", "2026-06-01 09:00", from: watch),
                       reading(.steps, 900, "2026-06-01 08:00", "2026-06-01 09:00", from: phone)]) == 1000)
    }

    @Test func thePhoneFillsInWhereTheWatchWasOff() {
        // The phone covers 8 to 10, the watch only 9 to 10. Half the phone's steps fall outside the watch.
        #expect(total([reading(.steps, 500, "2026-06-01 09:00", "2026-06-01 10:00", from: watch),
                       reading(.steps, 800, "2026-06-01 08:00", "2026-06-01 10:00", from: phone)]) == 900)
    }

    @Test func aGapInTheMiddleIsKept() {
        #expect(total([reading(.steps, 100, "2026-06-01 08:00", "2026-06-01 08:15", from: watch),
                       reading(.steps, 100, "2026-06-01 08:45", "2026-06-01 09:00", from: watch),
                       reading(.steps, 400, "2026-06-01 08:00", "2026-06-01 09:00", from: phone)]) == 400)
    }

    @Test func readingsThatOnlyTouchBothCount() {
        #expect(total([reading(.steps, 100, "2026-06-01 08:00", "2026-06-01 09:00", from: watch),
                       reading(.steps, 70, "2026-06-01 09:00", "2026-06-01 10:00", from: phone)]) == 170)
    }

    @Test func theOwnerCanPutAnotherSourceFirst() {
        let phoneFirst = OverlapResolver(preferred: ["phone"])
        let kept = phoneFirst.withoutOverlaps([reading(.steps, 1000, "2026-06-01 08:00", "2026-06-01 09:00", from: watch),
                                               reading(.steps, 900, "2026-06-01 08:00", "2026-06-01 09:00", from: phone)])
        #expect(kept.map(\.source) == [phone])
    }

    @Test func theSameReadingCopiedByAnotherAppCountsOnce() {
        let kept = resolver.withoutCopies([reading(.weight, 80, "2026-06-01 07:00", from: other),
                                           reading(.weight, 80, "2026-06-01 07:00", from: watch),
                                           reading(.weight, 80.4, "2026-06-01 07:00", from: phone),
                                           reading(.weight, 80, "2026-06-01 19:00", from: watch)])
        #expect(kept.count == 3)
        #expect(!kept.contains { $0.source == other })
    }
}
