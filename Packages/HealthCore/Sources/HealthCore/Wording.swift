import Foundation

/// Turns stored values into the text on screen, in the unit and rounding the owner chose.
public struct ValueFormat: Hashable, Sendable {
    public struct Parts: Hashable, Sendable {
        public var number: String
        public var unit: String
        public init(number: String, unit: String) { self.number = number; self.unit = unit }
        public var text: String { unit.isEmpty ? number : unit == "%" ? number + unit : "\(number) \(unit)" }
    }
    enum Style: Hashable, Sendable { case plain, duration, clock }

    public let metric: Metric
    let style: Style
    let unit: DisplayUnit
    let decimals: Int

    static let durationChoices = ["Hours and minutes", "Hours", "Minutes"]

    public init(_ metric: Metric, unit chosen: String? = nil, decimals: Int? = nil) {
        self.metric = metric
        if metric.isClockTime { style = .clock; unit = .minutes; self.decimals = 0; return }
        if metric.unit == .minutes {
            switch chosen {
            case "Hours": style = .plain; unit = .hours; self.decimals = decimals ?? 1
            case "Minutes": style = .plain; unit = .minutes; self.decimals = decimals ?? 0
            default: style = .duration; unit = .minutes; self.decimals = 0
            }
            return
        }
        style = .plain
        unit = metric.unit.choices.first { $0.symbol == chosen } ?? metric.unit
        self.decimals = decimals ?? (unit == .kilojoules ? 0 : metric.decimals)
    }

    var isDuration: Bool { style != .plain }

    public var unitChoices: [String] {
        metric.isClockTime ? [] : metric.unit == .minutes ? Self.durationChoices : metric.unit.choices.map(\.symbol)
    }
    public var unitName: String {
        switch style { case .clock: "Time of day"; case .duration: "Hours and minutes"; case .plain: unit == .hours ? "Hours" : unit == .minutes ? "Minutes" : unit.symbol }
    }

    public func parts(_ stored: Double) -> Parts {
        switch style {
        case .clock:
            let total = Int(stored.rounded()), minutes = ((total % 1440) + 1440) % 1440, hour = minutes / 60
            return Parts(number: "\(hour % 12 == 0 ? 12 : hour % 12):\(minutes % 60 < 10 ? "0" : "")\(minutes % 60)", unit: hour < 12 ? "am" : "pm")
        case .duration: return Self.duration(stored)
        case .plain: return Parts(number: Self.number(unit.shown(stored), decimals), unit: unit.symbol)
        }
    }
    public func text(_ stored: Double) -> String { parts(stored).text }

    /// A nightly wrist reading can be just a few hundredths away from usual.
    /// Convert the difference without the Fahrenheit offset. A rounded zero
    /// is described in words so it cannot be mistaken for an absolute reading.
    public func wristDeviation(_ reading: Double, from usual: Double) -> Parts {
        let delta = unit.shownChange(reading - usual)
        let precision = max(2, decimals)
        let number = Self.number(delta, precision)
        guard number != Self.number(0, precision) else { return Parts(number: "At usual", unit: "") }
        return Parts(number: (delta > 0 ? "+" : "") + number, unit: unit.symbol)
    }

    /// The size of a difference, without a sign. Shows one more decimal than a value would, so small changes are visible.
    public func amount(_ change: Double) -> String {
        switch style {
        case .clock, .duration: Self.duration(abs(change)).text
        case .plain:
            Parts(number: changeNumber(abs(unit.shownChange(change))), unit: unit.symbol).text
        }
    }
    public func change(_ change: Double) -> String {
        let size = amount(change)
        guard size.contains(where: { $0.isNumber && $0 != "0" }) else { return size }
        return (change > 0 ? "+" : "−") + size
    }
    private func changeNumber(_ size: Double) -> String {
        guard decimals == 0, size < 100, metric.rule != .total else { return Self.number(size, decimals) }
        let text = Self.number(size, 1)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }

    /// Reads a typed number back into the stored unit.
    public func stored(_ shown: Double) -> Double { unit.stored(shown) }
    /// For chart axes, where the unit is shown once.
    public func shown(_ stored: Double) -> Double { unit.shown(stored) }

    public func axis(_ stored: Double) -> String {
        switch style {
        case .clock:
            let p = parts(stored)
            return p.number.hasSuffix(":00") ? p.number.dropLast(3) + p.unit : p.number + p.unit
        case .duration:
            let hours = stored / 60
            return stored == 0 ? "0" : hours == hours.rounded() ? "\(Int(hours)) h" : stored < 60 ? "\(Int(stored))" : String(format: "%.1f h", hours)
        case .plain:
            let v = (unit.shown(stored) * 1e6).rounded() / 1e6
            if abs(v) >= 10_000 { return Self.number(v / 1000, v.truncatingRemainder(dividingBy: 1000) == 0 ? 0 : 1) + "k" }
            return Self.number(v, v == v.rounded() ? 0 : max(decimals, 1))
        }
    }

    public static func duration(_ minutes: Double) -> Parts {
        let total = Int(minutes.rounded())
        return total < 60 ? Parts(number: "\(total)", unit: "min") : Parts(number: "\(total / 60) h \(total % 60)", unit: "min")
    }

    /// Written out here so that it reads the same on every phone and in every test.
    static func number(_ value: Double, _ decimals: Int) -> String {
        let scale = pow(10, Double(decimals)), rounded = (abs(value) * scale).rounded()
        let whole = String(Int(rounded / scale)), sign = value < 0 && rounded > 0 ? "−" : ""
        var grouped = ""
        for (i, c) in whole.enumerated() { if i > 0, (whole.count - i) % 3 == 0 { grouped.append(",") }; grouped.append(c) }
        guard decimals > 0 else { return sign + grouped }
        let part = String(Int(rounded) % Int(scale))
        return sign + grouped + "." + String(repeating: "0", count: decimals - part.count) + part
    }
}

extension Metric {
    public var isClockTime: Bool { rule == .night(.bedtime) || rule == .night(.wakeTime) }
    /// Counted a night at a time.
    public var isNightly: Bool {
        if case .night = rule { return true }
        return rule == .averageAsleep || self == .wristTemperature || self == .breathingDisturbances
    }
    /// The name inside a sentence.
    static func inSentence(_ name: String) -> String {
        guard let first = name.split(separator: " ").first else { return name }
        // Keeps names such as "AFib burden" and "HRV" as they are.
        return first.dropFirst().contains(where: \.isUppercase) || first == "Vitamin" ? name : name.prefix(1).lowercased() + name.dropFirst()
    }
}

extension Day {
    static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    /// Such as "2 December".
    public var long: String { "\(parts.day) \(Self.months[parts.month - 1])" }
    /// Such as "2 Dec".
    public var short: String { "\(parts.day) \(Self.months[parts.month - 1].prefix(3))" }
    public var weekdayName: String { Self.weekdays[weekday - 1] }
    public var monthName: String { Self.months[parts.month - 1] }
    /// Such as "Fri 25 Dec".
    public var withWeekday: String { "\(weekdayName.prefix(3)) \(short)" }
}

/// Plain sentences for findings. Every number comes from the finding itself.
public struct FindingText: Hashable, Sendable {
    public var sentence: String
    public var detail: String

    /// `isPast` is for a period that ended before today, which is then named by its dates.
    public init(_ finding: Finding, name: String, format: ValueFormat, isPast: Bool = false) {
        let metric = format.metric, up = finding.change > 0, size = format.amount(finding.change)
        let count = finding.days.upperBound.ordinal - finding.days.lowerBound.ordinal + 1
        let night = metric.isNightly, isSleep = metric.id == Metric.sleep.id, sentenceName = Metric.inSentence(name)
        let plural = name.hasSuffix("s") && !name.hasSuffix("ss"), has = plural ? "have" : "has", isAre = plural ? "are" : "is"

        switch finding.kind {
        case .change:
            let before = count == 14 ? "the fortnight before" : count == 90 ? "the 3 months before" : count == 180 ? "the 6 months before"
                : count == 365 ? "the year before" : "the \(count) \(night ? "nights" : "days") before"
            sentence = isSleep ? "You slept \(size) \(up ? "more" : "less") a night than in \(before)."
                : metric.isClockTime ? "\(name) has been about \(size) \(up ? "later" : "earlier") than in \(before)."
                : "\(name) \(isAre) \(up ? "up" : "down") \(size) on \(before)."
        case .jump where isPast:
            sentence = "\(name) on \(finding.days.upperBound.short) \(plural ? "were" : "was") \(size) \(isSleep ? (up ? "longer" : "shorter") : metric.isClockTime ? (up ? "later" : "earlier") : (up ? "higher" : "lower")) than usual at the time."
        case .jump:
            sentence = isSleep ? "Last night’s sleep was \(size) \(up ? "longer" : "shorter") than your usual."
                : metric.isClockTime ? "\(metric.id == Metric.bedtime.id ? "Last night’s bedtime" : "Today’s wake time") was \(size) \(up ? "later" : "earlier") than your usual."
                : "\(name) \(plural ? "were" : "was") \(size) \(up ? "higher" : "lower") than your usual."
        case .run(let days):
            sentence = metric.isClockTime ? "\(name) has moved \(up ? "later" : "earlier") for \(days) recorded nights in a row."
                : "\(name) \(has) \(up ? "risen" : "fallen") for \(days) recorded \(night ? "nights" : "days") in a row."
        case .moreVariable:
            sentence = "\(name) \(has) varied more from \(night ? "night to night" : "day to day") than usual."
        case .drift:
            let over = count == 365 ? "the year" : count == 180 ? "the 6 months" : "\(count) days"
            sentence = "\(name) \(has) drifted \(metric.isClockTime ? (up ? "later" : "earlier") : (up ? "up" : "down")) by about \(size) over \(over)."
        case .sameTimeLastYear:
            sentence = "\(name) \(isPast ? (plural ? "were" : "was") : isAre) \(size) \(metric.isClockTime ? (up ? "later" : "earlier") : (up ? "higher" : "lower")) than \(isPast ? "a year earlier" : "this time last year")."
        case .season(let month):
            sentence = "\(name) \(plural ? "tend" : "tends") to \(metric.isClockTime ? "be latest" : "peak") around \(Day.months[month - 1]) each year."
        case .lowestWeek, .highestWeek:
            let a = finding.days.lowerBound, b = finding.days.upperBound
            let dates = a.parts.month == b.parts.month ? "\(a.parts.day) to \(b.long)" : "\(a.long) to \(b.long)"
            let kind = finding.kind == .lowestWeek ? (metric.isClockTime ? "earliest" : "lowest") : (metric.isClockTime ? "latest" : "highest")
            sentence = "Your \(kind) week for \(sentenceName) was \(dates)."
        }

        let span = isPast ? (count == 1 ? finding.days.upperBound.short : count > 200 ? "\(finding.days.lowerBound.long) to \(finding.days.upperBound.long)" : "\(finding.days.lowerBound.short) to \(finding.days.upperBound.short)")
            : count == 1 ? (night ? "One night" : "One day") : count == 365 ? "Last 12 months" : count == 180 ? "Last 6 months"
            : count == 90 ? "Last 3 months" : count == 730 ? "Last 2 years" : "Last \(count) days"
        detail = switch (finding.kind, finding.label) {
        case (_, nil): "A record, not a trend"
        case (.change(let shifted?), _): "\(span), shifted around \(shifted.long)"
        case (_, .early): "\(span), may be noise"
        default: span
        }
    }
}
