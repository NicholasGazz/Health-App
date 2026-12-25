import Foundation

/// A number being typed on the app's own keypad.
public struct NumberEntry: Hashable, Sendable {
    public enum Key: Hashable, Sendable { case digit(Int), point, delete }
    public private(set) var text = "0"
    public let decimals: Int
    static let longest = 9
    public init(decimals: Int) { self.decimals = decimals }

    public var isEmpty: Bool { text == "0" }
    public var value: Double? { isEmpty ? nil : Double(text.hasSuffix(".") ? String(text.dropLast()) : text) }

    public mutating func press(_ key: Key) {
        switch key {
        case .delete: text = text.count > 1 ? String(text.dropLast()) : "0"
        case .point: if decimals > 0, !text.contains(".") { text += "." }
        case .digit(let digit):
            if text == "0" { text = "\(digit)"; return }
            let after = text.firstIndex(of: ".").map { text.distance(from: $0, to: text.endIndex) - 1 } ?? 0
            if text.count < Self.longest, !text.contains(".") || after < decimals { text += "\(digit)" }
        }
    }
}

extension Metric {
    /// Things people measure or count themselves. This is a list of what is allowed, because asking iOS to save a type
    /// that Apple reserves for its own devices stops the app.
    public var canBeTyped: Bool {
        guard !readOnly, rule == .total || rule == .average else { return false }
        if apple == nil { return true }
        switch category {
        case .body, .nutrition, .vitals, .lab, .symptoms: return true
        default:
            return [.systolic, .restingHeartRate, .heartRate, .cardioFitness, .steps, .distance, .bloodOxygen, .forcedVitalCapacity, .forcedExpiratoryVolume,
                    .peakFlow, .inhalerUses].contains(self)
        }
    }
}

extension CustomMetric {
    public var canBeTyped: Bool { if case .typed = kind { true } else { false } }
}

extension ValueFormat {
    /// The unit a number is typed in. Hours and minutes are typed as minutes.
    public var entryUnit: String { style == .duration ? "min" : unit.symbol }
    public var entryDecimals: Int { decimals }
}

extension Reminder {
    /// Once a week on each chosen day, or every day. Apple counts weekdays from Sunday as 1.
    public var moments: [DateComponents] {
        weekdays.isEmpty ? [DateComponents(hour: time / 60, minute: time % 60)]
            : weekdays.sorted().map { DateComponents(hour: time / 60, minute: time % 60, weekday: $0 % 7 + 1) }
    }
}

extension UserDocument {
    /// The starting tags, then any others in use.
    public var tags: [String] { Note.firstTags + Set(notes.flatMap(\.tags)).subtracting(Note.firstTags).sorted() }

    public mutating func removeScore(_ score: Score, from tab: UUID) { edit(tab) { $0.cards.removeAll { $0.content == .score(score) } } }
}
