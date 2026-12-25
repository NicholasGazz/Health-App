import Foundation
import Testing
@testable import HealthCore

private let man42 = Person(age: 42, sex: .male), woman42 = Person(age: 42, sex: .female)

@Suite struct GuidelineTests {
    let book = GuidelineBook.standard

    @Test(arguments: [
        ("sleep", 7.0 * 60, GuidelineStatus.within), ("sleep", 6.4 * 60, .slightlyOutside), ("sleep", 5.9 * 60, .wellOutside),
        ("sleep", 9.5 * 60, .slightlyOutside), ("sleep", 10.2 * 60, .wellOutside),
        ("restingHeartRate", 63, .within), ("restingHeartRate", 52, .note), ("restingHeartRate", 104, .outside),
        ("bloodOxygen", 95, .within), ("bloodOxygen", 92, .slightlyOutside), ("bloodOxygen", 88, .wellOutside),
        ("systolic", 139, .within), ("systolic", 140, .wellOutside), ("diastolic", 90, .wellOutside),
        ("bodyMassIndex", 24.95, .within), ("bodyMassIndex", 25, .slightlyOutside), ("bodyMassIndex", 18.4, .wellOutside), ("bodyMassIndex", 30, .wellOutside),
        ("bodyTemperature", 37.9, .within), ("bodyTemperature", 38, .wellOutside), ("bodyTemperature", 34.8, .wellOutside),
        ("respiratoryRate", 14.9, .within), ("respiratoryRate", 20, .slightlyOutside), ("respiratoryRate", 11, .wellOutside),
        ("steps", 7000, .within), ("steps", 6999, .outside), ("timeAwake", 27, .outside),
        ("heartRateRecovery", 12, .slightlyOutside), ("heartRateRecovery", 13, .within),
        ("overnightHRV", 41, .noGuideline), ("weight", 80, .noGuideline), ("bloodGlucose", 9, .noGuideline),
        ("caffeine", 500, .slightlyOutside), ("caffeine", 601, .wellOutside),
    ] as [(MetricID, Double, GuidelineStatus)])
    func statusFollowsThePublishedLimits(_ metric: MetricID, _ value: Double, _ status: GuidelineStatus) {
        #expect(book.assess(metric, value, for: man42).status == status)
    }

    @Test func rangeDependsOnAgeAndSex() {
        #expect(book.assess(Metric.waist.id, 86, for: man42).status == .within)
        #expect(book.assess(Metric.waist.id, 86, for: woman42).status == .slightlyOutside)
        #expect(book.assess(Metric.sleep.id, 8.5 * 60, for: man42).status == .within)
        #expect(book.assess(Metric.sleep.id, 8.5 * 60, for: Person(age: 70, sex: .male)).status == .outside)
    }

    @Test func saysWhatIsMissingWhenAgeOrSexIsNotShared() {
        let noSex = book.assess(Metric.waist.id, 86, for: Person(age: 42, sex: nil))
        #expect(noSex.status == .noGuideline)
        #expect(noSex.reason == "Share your sex in Apple Health to choose the right range.")
        #expect(book.assess(Metric.sleep.id, 420, for: Person(age: nil, sex: .male)).reason == "Share your date of birth in Apple Health to choose the right range.")
        #expect(book.assess(Metric.sleep.id, 420, for: Person(age: 12, sex: .male)).reason == "No range was found for your age.")
    }

    @Test func typicalRangeComesFromTheRightAgeGroup() throws {
        let fitness = try #require(book.guideline(for: Metric.cardioFitness.id, person: man42))
        #expect(fitness.typical == 31.9...45.0)
        #expect(fitness.shown == "Typical 31.9 to 45 mL/kg/min")
        #expect(book.assess(Metric.cardioFitness.id, 60, for: man42).status == .noGuideline)
        #expect(book.guideline(for: Metric.allDayHRV.id, person: Person(age: 25, sex: .male))?.typical == nil)
        #expect(book.guideline(for: Metric.walkingSpeed.id, person: woman42)?.shown == "Typical 5.0 km/h")
    }

    @Test func shadedBandMatchesTheRange() throws {
        #expect(book.guideline(for: Metric.sleep.id, person: man42)?.band == GuidelineBand(low: 420, high: 540))
        #expect(book.guideline(for: Metric.steps.id, person: man42)?.band == GuidelineBand(low: 7000, high: nil))
        #expect(book.guideline(for: Metric.systolic.id, person: man42)?.band == GuidelineBand(low: nil, high: 140))
        #expect(book.guideline(for: Metric.bodyMassIndex.id, person: man42)?.band == GuidelineBand(low: 18.5, high: 25))
        #expect(book.guideline(for: Metric.heartRateRecovery.id, person: man42)?.band == GuidelineBand(low: 12, high: nil))
    }

    @Test func everyLimitNamesARealMetricAndASource() {
        for entry in book.entries {
            #expect(Metric.byID[entry.metric] != nil || ["cholesterolTotal", "cholesterolLDL", "cholesterolHDL", "triglycerides"].contains(entry.metric.rawValue), "\(entry.metric.rawValue)")
            if entry.hasBands { #expect(!entry.source.isEmpty && entry.url != nil) }
        }
    }

    @Test func aMetricWithNoEntryHasAReason() {
        #expect(book.assess(Metric.uvExposure.id, 3, for: man42).reason == "No published range was found for this measurement.")
    }
}

@Suite struct UrgentTests {
    private func advice(_ metric: Metric, _ value: Double, after: [Double] = []) -> UrgentAdvice? {
        UrgentAdvice.check(metric.id, latest: value, recentDays: after + [value])
    }

    @Test func urgentReadingsSayToCall000() throws {
        for (metric, value) in [(Metric.bloodOxygen, 88.0), (.bodyTemperature, 34.5), (.systolic, 185), (.diastolic, 125)] {
            let found = try #require(advice(metric, value))
            #expect(found.level == .urgent)
            #expect(found.steps.contains { $0.contains("000") })
        }
    }

    @Test func ordinaryReadingsSayNothing() {
        for (metric, value) in [(Metric.bloodOxygen, 90.0), (.bodyTemperature, 38.5), (.systolic, 180), (.restingHeartRate, 104), (.sleep, 200)] {
            #expect(advice(metric, value) == nil)
        }
    }

    @Test func restingHeartRateMustStayHigh() {
        #expect(advice(.restingHeartRate, 104, after: [101, 70])?.level == nil)
        #expect(advice(.restingHeartRate, 104, after: [102, 101])?.level == .seeDoctor)
    }

    @Test func lowGlucoseAsksForACheck() { #expect(advice(.bloodGlucose, 3.8)?.level == .checkNow) }
}
