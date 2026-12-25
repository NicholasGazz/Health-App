import Foundation
import Testing
@testable import HealthCore

@Suite struct ValueTextTests {
    @Test func numbersReadTheWayPeopleSayThem() {
        #expect(ValueFormat(.sleep).text(384) == "6 h 24 min")
        #expect(ValueFormat(.sleep).parts(384) == .init(number: "6 h 24", unit: "min"))
        #expect(ValueFormat(.sleep).text(420) == "7 h 0 min")
        #expect(ValueFormat(.timeAwake).text(27.4) == "27 min")
        #expect(ValueFormat(.bedtime).parts(-19) == .init(number: "11:41", unit: "pm"))
        #expect(ValueFormat(.bedtime).text(25) == "12:25 am")
        #expect(ValueFormat(.wakeTime).text(750) == "12:30 pm")
        #expect(ValueFormat(.steps).text(12345.4) == "12,345")
        #expect(ValueFormat(.weight).text(77.94) == "77.9 kg")
        #expect(ValueFormat(.bloodOxygen).text(97) == "97%")
        #expect(ValueFormat(.restingHeartRate).text(63) == "63 bpm")
        #expect(ValueFormat(.weight).text(-0.02) == "0.0 kg")
    }

    @Test func wristDeviationUsesTheChosenScaleWithoutAnOffset() {
        let c = ValueFormat(.wristTemperature)
        #expect(c.wristDeviation(35.63, from: 35.6).text == "+0.03 °C")
        #expect(c.wristDeviation(35.57, from: 35.6).text == "−0.03 °C")
        #expect(c.wristDeviation(35.599, from: 35.6).text == "At usual")
        #expect(c.wristDeviation(35.6, from: 35.6).text == "At usual")
        let f = ValueFormat(.wristTemperature, unit: "°F")
        #expect(f.wristDeviation(35.7, from: 35.6).text == "+0.18 °F")
    }

    @Test func changesCarryASign() {
        #expect(ValueFormat(.sleep).change(-29) == "−29 min")
        #expect(ValueFormat(.sleep).change(72) == "+1 h 12 min")
        #expect(ValueFormat(.bedtime).change(35) == "+35 min")
        #expect(ValueFormat(.restingHeartRate).change(1.24) == "+1.2 bpm")
        #expect(ValueFormat(.steps).change(-812) == "−812")
        #expect(ValueFormat(.restingHeartRate).change(0.01) == "0 bpm")
    }

    @Test func followsTheUnitAndRoundingYouChose() {
        #expect(ValueFormat(.weight, unit: "lb", decimals: 0).text(80) == "176 lb")
        #expect(ValueFormat(.weight, unit: "lb").change(1) == "+2.2 lb")
        #expect(ValueFormat(.sleep, unit: "Hours", decimals: 1).text(384) == "6.4 h")
        #expect(ValueFormat(.sleep, unit: "Minutes").text(384) == "384 min")
        #expect(ValueFormat(.bodyTemperature, unit: "°F").text(37) == "98.6 °F")
        #expect(ValueFormat(.weight, unit: "nonsense").text(80) == "80.0 kg")
        #expect(ValueFormat(.sleep).unitChoices == ["Hours and minutes", "Hours", "Minutes"])
        #expect(ValueFormat(.weight).unitChoices == ["kg", "lb", "st"])
        #expect(ValueFormat(.weight, unit: "lb").stored(176.37) - 80 < 0.01)
    }
}

@Suite struct FindingTextTests {
    private let last = Day(2026, 12, 25)

    @Test func anEarlierPeriodIsNamedByItsDates() {
        func past(_ metric: Metric, _ kind: Finding.Kind, _ change: Double, days: Int) -> FindingText {
            FindingText(Finding(metric: metric.id, kind: kind, label: .early, change: change, size: 1, days: (last - (days - 1))...last, comparedWith: nil),
                        name: metric.name, format: ValueFormat(metric), isPast: true)
        }
        #expect(past(.sleep, .jump, -90, days: 1).sentence == "Sleep on 25 Dec was 1 h 30 min shorter than usual at the time.")
        #expect(past(.bedtime, .jump, 60, days: 1).sentence == "Bedtime on 25 Dec was 1 h 0 min later than usual at the time.")
        #expect(past(.sleep, .change(shifted: nil), 30, days: 7).detail == "19 Dec to 25 Dec, may be noise")
        #expect(past(.weight, .sameTimeLastYear, 2, days: 30).sentence == "Weight was 2.0 kg higher than a year earlier.")
    }

    private func text(_ metric: Metric, _ kind: Finding.Kind, _ label: Finding.Label?, _ change: Double, days: Int, before: Int? = nil) -> FindingText {
        FindingText(Finding(metric: metric.id, kind: kind, label: label, change: change, size: 1, days: (last - (days - 1))...last,
                            comparedWith: before.map { (last - days - ($0 - 1))...(last - days) }), name: metric.name, format: ValueFormat(metric))
    }

    @Test func plainSentencesForEachKind() {
        #expect(text(.sleep, .change(shifted: nil), .early, -29, days: 30, before: 30).sentence == "You slept 29 min less a night than in the 30 nights before.")
        #expect(text(.bedtime, .change(shifted: nil), .likely, 35, days: 14, before: 14).sentence == "Bedtime has been about 35 min later than in the fortnight before.")
        #expect(text(.restingHeartRate, .change(shifted: nil), .early, 2.4, days: 14, before: 14).sentence == "Resting heart rate is up 2.4 bpm on the fortnight before.")
        #expect(text(.sleep, .jump, .early, -150, days: 1, before: 28).sentence == "Last night’s sleep was 2 h 30 min shorter than your usual.")
        #expect(text(.bedtime, .jump, .early, 74, days: 1, before: 28).sentence == "Last night’s bedtime was 1 h 14 min later than your usual.")
        #expect(text(.restingHeartRate, .jump, .early, 9, days: 1, before: 28).sentence == "Resting heart rate was 9 bpm higher than your usual.")
        #expect(text(.weight, .run(days: 6), .early, -0.8, days: 7).sentence == "Weight has fallen for 6 recorded days in a row.")
        #expect(text(.steps, .moreVariable(times: 1.8), .early, 900, days: 30, before: 30).sentence == "Steps have varied more from day to day than usual.")
        #expect(text(.restingHeartRate, .drift(perWeek: -0.1), .established, -4.1, days: 365).sentence == "Resting heart rate has drifted down by about 4.1 bpm over the year.")
        #expect(text(.weight, .sameTimeLastYear, .likely, 1.8, days: 90, before: 90).sentence == "Weight is 1.8 kg higher than this time last year.")
        #expect(text(.sleep, .season(highestMonth: 7), .likely, 40, days: 730).sentence == "Sleep tends to peak around July each year.")
        #expect(text(.restingHeartRate, .lowestWeek, nil, -4, days: 7).sentence == "Your lowest week for resting heart rate was 19 to 25 December.")
    }

    @Test func earlySignsSayTheyMayBeNoise() {
        #expect(text(.weight, .change(shifted: nil), .early, 0.5, days: 14, before: 14).detail == "Last 14 days, may be noise")
        #expect(text(.weight, .change(shifted: Day(2026, 12, 2)), .likely, 0.5, days: 30, before: 30).detail == "Last 30 days, shifted around 2 December")
        #expect(text(.weight, .jump, .early, 0.5, days: 1, before: 28).detail == "One day, may be noise")
        #expect(text(.sleep, .jump, .early, 90, days: 1, before: 28).detail == "One night, may be noise")
        #expect(text(.weight, .lowestWeek, nil, 0.5, days: 7).detail == "A record, not a trend")
    }
}
