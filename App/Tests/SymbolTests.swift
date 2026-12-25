import HealthCore
import UIKit
import XCTest

/// A symbol that does not exist is drawn as an empty space, with no error.
final class SymbolTests: XCTestCase {
    private static let onScreens = """
        alarm app applewatch arrow.clockwise arrow.down arrow.right arrow.up arrow.up.forward.app arrow.uturn.backward arrow.uturn.forward bed.double bell bolt book
        brain.head.profile calendar chart.line.uptrend.xyaxis checklist checkmark checkmark.circle checkmark.circle.fill checkmark.shield chevron.left chevron.right
        chevron.up.chevron.down circle circle.dashed clock delete.left diamond doc doc.text doc.zipper drop dumbbell ellipsis exclamationmark.triangle eye.slash
        figure.run figure.walk flag flag.fill folder fork.knife function gearshape heart heart.text.square info.circle iphone keyboard leaf line.3.horizontal link
        list.bullet lock lungs magnifyingglass minus minus.circle minus.circle.fill moon number paintpalette pencil phone.fill pills plus plus.circle.fill
        plus.square.on.square questionmark rectangle.split.1x2 scalemass sensor.tag.radiowaves.forward slider.horizontal.3 square.and.arrow.down square.and.arrow.up
        square.and.pencil square.grid.2x2 square.on.square star sun.max tablecells tag tag.fill trash wand.and.stars waveform.path.ecg testtube.2 bandage thermometer.medium figure.roll ear xmark xmark.circle.fill
        """.split(whereSeparator: \.isWhitespace).map(String.init)

    func testEverySymbolExists() {
        let names = Set(Self.onScreens + Metric.all.map(\.symbol) + RecordKind.allCases.map(\.symbol)
                        + Score.allCases.map(\.symbol) + TabPage.templates.map { $0.tab.symbol })
        XCTAssertEqual(names.filter { UIImage(systemName: $0) == nil }.sorted(), [])
    }
}
