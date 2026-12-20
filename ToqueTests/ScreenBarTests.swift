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
        let name = PalcoName(title: "shiplog.dev", highlight: "log", dim: ".dev")
        XCTAssertEqual(name.highlight, 4 ..< 7)
        XCTAssertEqual(name.dim, 7 ..< 11)
    }

    func testPalcoNameLeavesOutPartsThatAreNotThere() {
        let name = PalcoName(title: "toque", highlight: "log", dim: ".dev")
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
        let json = #"[{"type": "palco", "title": "shiplog.dev", "highlight": "log", "dim": ".dev"}, {"type": "palco"}]"#
        let items = try JSONDecoder().decode([BarItemDefinition].self, from: Data(json.utf8))
        guard case let .palco(title, highlight, dim) = items[0].type else { return XCTFail("not a palco item") }
        XCTAssertEqual(title, "shiplog.dev")
        XCTAssertEqual(highlight, "log")
        XCTAssertEqual(dim, ".dev")
        guard case let .palco(none, _, _) = items[1].type else { return XCTFail("not a palco item") }
        XCTAssertNil(none)
    }

    // MARK: Palco character

    func testPalcoCharacterReadsPartsPivotsAndColors() throws {
        let json = #"""
        {"parts": {"body": {"ellipse": [38, 47, 108, 108]}, "arm": "M128 126c9 13 23 16 35 8",
                   "sound": [{"rect": [222, 58, 20, 11, 5.5]}], "eye": [{"ellipse": [90, 80, 10, 10]}, {"ellipse": [110, 80, 10, 10]}]},
         "pivots": {"arm": [128, 126]},
         "colors": {"outline": "#0C2B21", "sound": ["#FF7A2F"]}}
        """#
        let dict = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        let c = try XCTUnwrap(PalcoCharacter(json: dict))
        XCTAssertEqual(c.corpo.boundingBox, CGRect(x: 38, y: 47, width: 108, height: 108))
        XCTAssertEqual(c.braco.boundingBoxOfPath.maxX, 163, accuracy: 0.5)
        XCTAssertEqual(c.s1.boundingBox, CGRect(x: 222, y: 58, width: 20, height: 11))
        XCTAssertTrue(c.s2.isEmpty)
        XCTAssertEqual(c.olho.boundingBox, CGRect(x: 90, y: 80, width: 30, height: 10))
        XCTAssertTrue(c.rabo.isEmpty, "a part left out is not drawn")
        XCTAssertEqual(c.oBraco, CGPoint(x: 128, y: 126))
        XCTAssertEqual(c.oTodo, PalcoCharacter().oTodo, "a pivot left out keeps the default")
        XCTAssertNotNil(c.contorno)
        XCTAssertNotNil(c.sons[0])
        XCTAssertNil(c.sons[1])
        XCTAssertNil(c.corpoCor, "a colour left out comes from the theme")
    }

    func testBuiltInCharacterTakesItsColoursFromTheTheme() {
        let saved = PalcoCharacter.current
        defer { PalcoCharacter.current = saved }
        PalcoCharacter.current = .toque
        XCTAssertEqual(Boa.corpoCor, Palco.folha)
        XCTAssertEqual(Boa.tenisCor, Palco.manga)
        XCTAssertEqual(Boa.estrelaCor, Palco.papel)
        XCTAssertEqual(Boa.contorno, Palco.tinta)
        XCTAssertEqual(Boa.somCor(0), Palco.manga)
        XCTAssertEqual(Boa.somCor(1), Palco.tinta)
        _ = Boa()
    }

    func testFaceReadsOnLightAndDarkBodies() {
        let saved = (PalcoCharacter.current, Palco.tinta, Palco.folha)
        defer { (PalcoCharacter.current, Palco.tinta, Palco.folha) = saved }
        PalcoCharacter.current = .toque
        Palco.folha = Palco.amareloPadrao
        Palco.tinta = Palco.papel // Palco Night: light ink
        XCTAssertEqual(Boa.rostoCor, Palco.mata, "dark face on the yellow key at night")
        Palco.tinta = Palco.mata
        XCTAssertEqual(Boa.rostoCor, Palco.mata)
        Palco.folha = Palco.mata
        XCTAssertEqual(Boa.rostoCor, Palco.papel, "light face on a dark body")
        var outlined = PalcoCharacter.toque
        outlined.contorno = Palco.manga
        PalcoCharacter.current = outlined
        XCTAssertEqual(Boa.rostoCor, Palco.manga, "a file's outline keeps its face colour")
    }

    func testPalcoTitleTakesTheLightInkBackAfterAPress() {
        let saved = (TouchBarMotion.palco, Palco.tinta)
        defer { (TouchBarMotion.palco, Palco.tinta) = saved }
        TouchBarMotion.palco = true
        Palco.tinta = Palco.papel // Palco Night
        let item = CustomButtonTouchBarItem(identifier: NSTouchBarItem.Identifier("t.palco.night"), title: "build")
        item.textColor = Palco.papel
        func ink() -> NSColor? {
            item.button.attributedTitle.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        }
        item.setPressedFill(true)
        XCTAssertEqual(ink(), Palco.mata, "dark under the marker")
        item.setPressedFill(false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        XCTAssertEqual(ink(), Palco.papel, "light again once the marker has left")
    }

    func testACharacterWithoutClosedOrStarEyesKeepsItsEyes() throws {
        let json = #"{"parts": {"body": {"rect": [48, 52, 102, 94, 28]}, "eye": {"ellipse": [80, 83, 13, 18]}}}"#
        let dict = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        let drawn = try XCTUnwrap(PalcoCharacter(json: dict))
        XCTAssertEqual(Boa.olho(brilho: 0.1, personagem: drawn), .normal, "no eyeClosed: the eyes stay open in the dark")
        XCTAssertEqual(Boa.olho(brilho: 1, personagem: drawn), .normal, "no eyeStar: the eyes stay at full brightness")
        XCTAssertEqual(Boa.olho(brilho: 0.1, personagem: .toque), .sono)
        XCTAssertEqual(Boa.olho(brilho: 1, personagem: .toque), .estrela)
        XCTAssertEqual(Boa.olho(brilho: 0.6, personagem: .toque), .normal)
    }

    func testPalcoCharacterNeedsParts() {
        XCTAssertNil(PalcoCharacter(json: ["colors": ["body": "#FFFFFF"]]))
    }

    func testBuiltInCharacterFitsTheBox() {
        let box = CGRect(x: 14, y: 28, width: 234, height: 168)
        let c = PalcoCharacter.toque
        for part in [c.corpo, c.corpoSombra, c.rabo, c.tenisFrente, c.tenisTras, c.braco, c.s1, c.s2, c.s3] {
            XCTAssertTrue(box.contains(part.boundingBoxOfPath), "\(part.boundingBoxOfPath)")
        }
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
