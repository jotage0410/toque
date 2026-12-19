import AppKit
import XCTest
@testable import Toque

/// The bar on screen: where the panel goes, and the mouse driving the same recognizers as a finger. Also the
/// Palco name and the Elástica colours, which the screen bar made visible on light themes.
final class ScreenBarTests: XCTestCase {
    // A 1440 x 900 screen with a 70 pt Dock at the bottom and a 25 pt menu bar.
    private let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)
    private let visible = NSRect(x: 0, y: 70, width: 1440, height: 805)

    // MARK: Placement

    func testBarSitsCentredAboveTheDock() {
        let placement = ScreenBarPlacement(screen: screen, visible: visible, scale: 1, position: .bottom)
        XCTAssertEqual(placement.scale, 1)
        XCTAssertEqual(placement.frame.size, ScreenBarPlacement.logicalSize)
        XCTAssertEqual(placement.frame.minY, visible.minY + ScreenBarPlacement.gap)
        XCTAssertEqual(placement.frame.midX, visible.midX, accuracy: 1)
    }

    func testBarAtTheTopSitsUnderTheMenuBar() {
        let placement = ScreenBarPlacement(screen: screen, visible: visible, scale: 1.25, position: .top)
        XCTAssertEqual(placement.frame.maxY, visible.maxY - ScreenBarPlacement.gap, accuracy: 1)
        XCTAssertEqual(placement.frame.width, (ScreenBarPlacement.logicalSize.width * 1.25).rounded())
    }

    func testBarShrinksToFitANarrowScreen() {
        let narrow = NSRect(x: 0, y: 0, width: 1024, height: 768)
        let placement = ScreenBarPlacement(screen: narrow, visible: narrow, scale: 1.5, position: .bottom)
        XCTAssertLessThan(placement.scale, 1.5)
        XCTAssertLessThanOrEqual(placement.frame.width, narrow.width - 2 * ScreenBarPlacement.gap + 1)
        XCTAssertGreaterThanOrEqual(placement.frame.minX, narrow.minX)
    }

    func testBarFollowsAScreenOnTheLeft() {
        let left = NSRect(x: -1920, y: 0, width: 1920, height: 1080)
        let placement = ScreenBarPlacement(screen: left, visible: left, scale: 1, position: .bottom)
        XCTAssertEqual(placement.frame.midX, left.midX, accuracy: 1)
        XCTAssertEqual(placement.revealStrip.minY, left.minY)
        XCTAssertEqual(placement.revealStrip.width, placement.frame.width)
    }

    // MARK: The mouse as a finger

    func testClickIsATapAndAMissedReleaseIsNot() {
        let button = CustomButtonTouchBarItem(identifier: .init("test.click"), title: "x")
        var taps = 0
        button.actions = [ItemAction(trigger: .singleTap) { taps += 1 }]
        let recognizer = button.view.gestureRecognizers.compactMap { $0 as? MultiClickGestureRecognizer }.first
        let pointer = try? XCTUnwrap(recognizer)
        pointer?.pointerBegan(at: .zero)
        pointer?.pointerEnded(at: .zero, cancelled: false)
        XCTAssertEqual(taps, 1)
        pointer?.pointerBegan(at: .zero)
        pointer?.pointerEnded(at: .zero, cancelled: true)
        XCTAssertEqual(taps, 1, "letting go outside the button cancels, as with a finger")
    }

    func testHoldingTheMouseIsALongPress() {
        let button = CustomButtonTouchBarItem(identifier: .init("test.hold"), title: "x")
        var long = 0
        button.actions = [ItemAction(trigger: .longTap) { long += 1 }]
        let recognizer = button.view.gestureRecognizers.compactMap { $0 as? LongPressGestureRecognizer }.first
        let pointer = try? XCTUnwrap(recognizer)
        pointer?.pointerBegan(at: .zero)
        RunLoop.main.run(until: Date().addingTimeInterval((pointer?.recognizeTimeout ?? 0.4) + 0.2))
        XCTAssertEqual(long, 1)
        XCTAssertEqual(pointer?.pointerAnswered, true, "the tap that follows the release is suppressed")
        pointer?.pointerEnded(at: .zero, cancelled: false)
    }

    // MARK: Palco name

    func testPalcoNameDefaultsToToqueWithoutHighlight() {
        let name = PalcoName()
        XCTAssertEqual(String(name.letters), "toque")
        XCTAssertNil(name.highlight)
        XCTAssertNil(name.dim)
    }

    func testPalcoNameFindsTheHighlightAndTheDimmedPart() {
        let name = PalcoName(title: "mandaboa.com", highlight: "boa", dim: ".com")
        XCTAssertEqual(name.highlight, 5 ..< 8)
        XCTAssertEqual(name.dim, 8 ..< 12)
    }

    func testPalcoNameLeavesOutPartsThatAreNotThere() {
        let name = PalcoName(title: "toque", highlight: "boa", dim: ".com")
        XCTAssertNil(name.highlight)
        XCTAssertNil(name.dim)
    }

    func testPalcoNameDimNeverOverlapsTheHighlight() {
        let name = PalcoName(title: "abab", highlight: "ab", dim: "ab")
        XCTAssertEqual(name.highlight, 0 ..< 2)
        XCTAssertEqual(name.dim, 2 ..< 4)
        let accents = PalcoName(title: "ação.br", highlight: "ção", dim: ".br")
        XCTAssertEqual(accents.highlight, 1 ..< 4)
        XCTAssertEqual(accents.dim, 4 ..< 7)
    }

    func testPalcoItemReadsTitleHighlightAndDim() throws {
        let json = #"[{"type": "palco", "title": "mandaboa.com", "highlight": "boa", "dim": ".com"}, {"type": "palco"}]"#
        let items = try JSONDecoder().decode([BarItemDefinition].self, from: Data(json.utf8))
        guard case let .palco(title, highlight, dim) = items[0].type else { return XCTFail("not a palco item") }
        XCTAssertEqual(title, "mandaboa.com")
        XCTAssertEqual(highlight, "boa")
        XCTAssertEqual(dim, ".com")
        guard case let .palco(none, _, _) = items[1].type else { return XCTFail("not a palco item") }
        XCTAssertNil(none)
    }

    // MARK: Elástica on light themes

    func testElasticaNumberReadsOnTheFill() {
        let yellow = NSColor(srgbRed: 1, green: 0.88, blue: 0.29, alpha: 1)
        let paper = NSColor(srgbRed: 0.98, green: 0.97, blue: 0.94, alpha: 1)
        let ink = NSColor(srgbRed: 0.12, green: 0.11, blue: 0.09, alpha: 1)
        XCTAssertEqual(CustomSliderCell.readable(on: yellow, paper, ink), ink)
        XCTAssertEqual(CustomSliderCell.readable(on: NSColor(srgbRed: 0.1, green: 0.2, blue: 0.6, alpha: 1), ink, paper), paper)
    }
}
