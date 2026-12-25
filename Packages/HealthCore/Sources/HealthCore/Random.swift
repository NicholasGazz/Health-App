import Foundation

/// The same seed always gives the same numbers, so sample data and checks can be repeated.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(_ seed: UInt64) { state = seed }

    /// SplitMix64.
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0 up to 1.
    public mutating func fraction() -> Double { Double(next() >> 11) / 9_007_199_254_740_992 }

    /// A bell curve around `mean`.
    public mutating func normal(_ mean: Double = 0, _ spread: Double = 1) -> Double {
        mean + spread * (-2 * log(1 - fraction())).squareRoot() * cos(2 * .pi * fraction())
    }
}
