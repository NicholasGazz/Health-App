import HealthCore
import SwiftUI
import UIKit

/// Colours from the approved canvas. Each has a light, a dark and a higher-contrast value.
enum Theme {
    static let background = colour(0xF1F1F4, 0x17181C, highDark: 0x000000)
    static let card = colour(0xFFFFFF, 0x25262D)
    static let raised = colour(0xE6E7EC, 0x32343D)
    static let line = colour(0xDCDDE3, 0x3A3C46, highLight: 0x8B8E9A, highDark: 0x8B8E9A)
    static let text = colour(0x16171B, 0xF4F4F6, highLight: 0x000000, highDark: 0xFFFFFF)
    static let sub = colour(0x555863, 0xA9ABB6, highLight: 0x33353D, highDark: 0xDCDDE3)
    static let faint = colour(0x666975, 0x8B8E9A, highLight: 0x33353D, highDark: 0xDCDDE3)
    static let selected = colour(0xFFFFFF, 0x4A4D59)
    static let onAccent = colour(0xFFFFFF, 0x10211E)
    static let caution = colour(0x8A5A00, 0xF2BE62, highLight: 0x5F3E00)
    static let warning = colour(0xB5391A, 0xFF8F70, highLight: 0x8A240B)
    static let emergency = Color(red: 0xC6 / 255, green: 0x2F / 255, blue: 0x22 / 255)

    static let margin: CGFloat = 16
    static let radius: CGFloat = 22

    static func colour(_ light: UInt32, _ dark: UInt32, highLight: UInt32? = nil, highDark: UInt32? = nil) -> Color {
        Color(uiColor: UIColor { traits in
            let high = traits.accessibilityContrast == .high
            return ui(traits.userInterfaceStyle == .dark ? (high ? highDark ?? dark : dark) : (high ? highLight ?? light : light))
        })
    }
    private static func ui(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

extension Tint {
    var colour: Color {
        switch self {
        case .teal: Theme.colour(0x0B7468, 0x5FD0C0, highLight: 0x07534A)
        case .violet: Theme.colour(0x4A55C4, 0x9DA8FF, highLight: 0x333C9C)
        case .coral: Theme.colour(0xC03A34, 0xFF8F86, highLight: 0x8F211C)
        case .amber: Theme.colour(0x8A5A00, 0xF2BE62, highLight: 0x5F3E00)
        case .lime: Theme.colour(0x4B7212, 0xA6D86A, highLight: 0x34520A)
        }
    }
}

extension Metric.Category {
    var symbol: String {
        switch self {
        case .activity: "figure.run"
        case .body: "scalemass"
        case .cycle: "calendar"
        case .hearing: "ear"
        case .heart: "heart"
        case .lab: "testtube.2"
        case .wellbeing: "brain.head.profile"
        case .mobility: "figure.walk"
        case .nutrition: "fork.knife"
        case .respiratory: "lungs"
        case .sleep: "moon"
        case .symptoms: "bandage"
        case .vitals: "thermometer.medium"
        case .wheelchair: "figure.roll"
        case .other: "square.grid.2x2"
        }
    }
    var about: String {
        switch self {
        case .activity: "Steps, energy, workouts"
        case .body: "Weight, waist, body fat"
        case .cycle: "Periods, tests and symptoms"
        case .hearing: "Headphone and noise levels"
        case .heart: "Pulse, HRV, blood pressure"
        case .lab: "Glucose, breathing tests"
        case .wellbeing: "State of mind, questionnaires"
        case .mobility: "Walking speed, steadiness"
        case .nutrition: "Water, fibre, caffeine"
        case .respiratory: "Breathing rate, blood oxygen"
        case .sleep: "Duration, stages, bedtime"
        case .symptoms: "Headache, fatigue, others"
        case .vitals: "Temperature and circulation"
        case .wheelchair: "Pushes and distance"
        case .other: "Medications, vision and the rest"
        }
    }
}

extension AppSettings.Density {
    var gap: CGFloat { self == .compact ? 8 : 14 }
    var tileGap: CGFloat { self == .compact ? 8 : 10 }
    var padding: CGFloat { self == .compact ? 12 : 16 }
}

/// A font size from the canvas that still follows the owner's text size.
private struct Scaled: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    init(_ size: CGFloat, _ weight: Font.Weight) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: size >= 34 ? .largeTitle : size >= 20 ? .title3 : size >= 15 ? .body : .footnote)
        self.weight = weight
    }
    func body(content: Content) -> some View { content.font(.system(size: size, weight: weight)) }
}

extension View {
    func type(_ size: CGFloat, _ weight: Font.Weight = .regular, _ colour: Color = Theme.text) -> some View {
        modifier(Scaled(size, weight)).foregroundStyle(colour)
    }
    func card(_ padding: CGFloat = 16) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading).background(Theme.card, in: .rect(cornerRadius: Theme.radius))
    }
    /// Liquid Glass where the phone has it.
    @ViewBuilder func floating(in shape: some Shape) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            background(.regularMaterial, in: shape).overlay { shape.stroke(Theme.line, lineWidth: 0.5) }
        }
    }
}
