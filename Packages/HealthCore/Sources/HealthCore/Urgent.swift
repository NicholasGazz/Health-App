/// Fixed wording for readings that may need care soon. It never diagnoses.
public struct UrgentAdvice: Hashable, Sendable {
    public enum Level: Sendable { case urgent, seeDoctor, checkNow }
    public var level: Level
    public var title: String
    public var intro: String
    public var steps: [String]
    public var source: String

    static let worse = "Do not wait for a second reading if you have chest pain, trouble breathing, confusion or fainting. Call 000."

    /// Which reading of the day to check. Watches often misread blood oxygen for a moment, so that uses the day's average.
    /// Things measured by hand use the worst reading of the day.
    public static func value(_ day: DailySummary) -> Double {
        switch day.metric {
        case Metric.systolic.id, Metric.diastolic.id: day.high
        case Metric.bodyTemperature.id, Metric.bloodGlucose.id: day.low
        default: day.value
        }
    }

    /// `recentDays` are the last recorded days, oldest first, ending with the latest.
    public static func check(_ metric: MetricID, latest: Double, recentDays: [Double]) -> UrgentAdvice? {
        switch metric {
        case Metric.bloodOxygen.id where latest < 90:
            UrgentAdvice(level: .urgent, title: "Blood oxygen read \(Int(latest.rounded()))%",
                         intro: "Healthy readings are usually 95% or more. Watches can be wrong, so check it now.",
                         steps: ["Sit still, warm your hand and measure again.", "If it is still under 90%, get urgent medical care.",
                                 "Do not wait for a second reading if you have chest pain, trouble breathing, confusion or blue lips. Call 000."],
                         source: "World Health Organization pulse oximetry manual")
        case Metric.bodyTemperature.id where latest < 35:
            UrgentAdvice(level: .urgent, title: "Body temperature read \(latest.formatted1) °C",
                         intro: "Under 35.0 °C is called hypothermia. Check it now, because thermometers can be wrong.",
                         steps: ["Measure again.", "If it is still under 35.0 °C, get warm and dry, and get urgent medical care.",
                                 "Call 000 if you are confused, very drowsy or have stopped shivering."],
                         source: "Healthdirect, May 2026")
        case Metric.systolic.id where latest > 180, Metric.diastolic.id where latest > 120:
            UrgentAdvice(level: .urgent, title: "Very high blood pressure reading",
                         intro: "One reading can be high for many reasons, so check it now.",
                         steps: ["Sit quietly for a few minutes and measure again.",
                                 "If it is still over 180/120, contact a doctor straight away.",
                                 "Call 000 if you have chest pain, shortness of breath, back pain, numbness, weakness, or changes to your sight or speech."],
                         source: "American Heart Association")
        case Metric.restingHeartRate.id where recentDays.count >= 3 && recentDays.suffix(3).allSatisfy { $0 > 100 }:
            UrgentAdvice(level: .seeDoctor, title: "Resting heart rate has stayed over 100",
                         intro: "It has been above 100 bpm on your last 3 recorded days.",
                         steps: ["Make an appointment with your doctor.", worse], source: "Healthdirect, May 2026")
        case Metric.bloodGlucose.id where latest < 4:
            UrgentAdvice(level: .checkNow, title: "Low blood glucose reading",
                         intro: "Under 4.0 mmol/L is low, above all if you take insulin or other diabetes medicine.",
                         steps: ["If you have diabetes, follow your low glucose plan now.", "Measure again in 10 to 15 minutes.",
                                 "Someone with you should call 000 if you become drowsy, confused or cannot swallow."],
                         source: "National Diabetes Services Scheme, February 2026")
        default: nil
        }
    }
}

extension Double {
    var formatted1: String { let t = (self * 10).rounded() / 10; return t == t.rounded() ? "\(Int(t)).0" : "\(t)" }
}
