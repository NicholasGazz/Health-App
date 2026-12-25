import Testing
@testable import HealthCore

@Suite struct UnitTests {
    @Test func convertsThereAndBack() {
        for unit in DisplayUnit.all {
            #expect(abs(unit.stored(unit.shown(37.3)) - 37.3) < 1e-9, "\(unit.symbol)")
        }
    }

    @Test func matchesKnownConversions() {
        #expect(abs(DisplayUnit.pounds.shown(100) - 220.462) < 0.001)
        #expect(abs(DisplayUnit.fahrenheit.shown(37) - 98.6) < 1e-9)
        #expect(abs(DisplayUnit.kilojoules.shown(100) - 418.4) < 1e-9)
        #expect(abs(DisplayUnit.miles.shown(5) - 3.10686) < 0.0001)
        #expect(abs(DisplayUnit.inches.shown(86) - 33.858) < 0.001)
    }

    @Test func aDifferenceIgnoresTheZeroPoint() {
        #expect(abs(DisplayUnit.fahrenheit.shownChange(1) - 1.8) < 1e-9)
    }
}
