/// Values are stored in one metric unit and converted only for display.
public struct DisplayUnit: Hashable, Sendable {
    public var symbol: String
    var scale: Double
    var offset: Double

    init(_ symbol: String, _ scale: Double = 1, offset: Double = 0) {
        self.symbol = symbol; self.scale = scale; self.offset = offset
    }

    public func shown(_ stored: Double) -> Double { stored * scale + offset }
    public func stored(_ shown: Double) -> Double { (shown - offset) / scale }
    /// Converts a difference, where a zero point such as 32 °F does not apply.
    public func shownChange(_ change: Double) -> Double { change * scale }

    public static let count = DisplayUnit("")
    public static let percent = DisplayUnit("%")
    public static let minutes = DisplayUnit("min")
    public static let milliseconds = DisplayUnit("ms")
    public static let beatsPerMinute = DisplayUnit("bpm")
    public static let breathsPerMinute = DisplayUnit("a min")
    public static let oxygenUptake = DisplayUnit("mL/kg/min")

    public static let hours = DisplayUnit("h", 1 / 60.0)
    public static let grams = DisplayUnit("g")
    public static let milligrams = DisplayUnit("mg")
    public static let micrograms = DisplayUnit("µg")
    public static let millilitres = DisplayUnit("mL")
    public static let litres = DisplayUnit("L")
    public static let litresPerMinute = DisplayUnit("L/min")
    public static let decibels = DisplayUnit("dB")
    public static let watts = DisplayUnit("W")
    public static let metres = DisplayUnit("m")
    public static let metresPerSecond = DisplayUnit("m/s")
    public static let kilometresPerHour = DisplayUnit("km/h")
    public static let milesPerHour = DisplayUnit("mph", 1 / 1.609344)
    public static let perMinute = DisplayUnit("per min")
    public static let mercury = DisplayUnit("mmHg")
    public static let glucose = DisplayUnit("mmol/L")
    public static let glucoseMilligrams = DisplayUnit("mg/dL", 18.0156)
    public static let internationalUnits = DisplayUnit("IU")
    public static let microsiemens = DisplayUnit("µS")
    public static let drinks = DisplayUnit("drinks")
    public static let effort = DisplayUnit("of 10")
    public static let energyRate = DisplayUnit("kcal/h/kg")

    public static let kilograms = DisplayUnit("kg")
    public static let pounds = DisplayUnit("lb", 1 / 0.45359237)
    public static let stone = DisplayUnit("st", 1 / 6.35029318)
    public static let centimetres = DisplayUnit("cm")
    public static let inches = DisplayUnit("in", 1 / 2.54)
    public static let kilometres = DisplayUnit("km")
    public static let miles = DisplayUnit("mi", 1 / 1.609344)
    public static let kilocalories = DisplayUnit("kcal")
    public static let kilojoules = DisplayUnit("kJ", 4.184)
    public static let celsius = DisplayUnit("°C")
    public static let fahrenheit = DisplayUnit("°F", 1.8, offset: 32)

    /// Units that can stand in for one another.
    static let families: [[DisplayUnit]] = [
        [.kilograms, .pounds, .stone], [.centimetres, .inches], [.kilometres, .miles],
        [.kilocalories, .kilojoules], [.celsius, .fahrenheit], [.glucose, .glucoseMilligrams], [.kilometresPerHour, .milesPerHour],
    ]
    static let all = families.flatMap { $0 }

    /// What the owner can switch this unit to, itself included.
    public var choices: [DisplayUnit] { Self.families.first { $0.contains(self) } ?? [self] }
}
