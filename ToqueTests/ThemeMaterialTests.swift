import XCTest
@testable import Toque

/// Materials (`material` and the look keys) and RGB effects (`effect`): parsing, defaults, limits and which
/// key wins.
final class ThemeMaterialTests: XCTestCase {
    private func decode(_ json: String) throws -> [BarItemDefinition] {
        try JSONDecoder().decode([BarItemDefinition].self, from: Data(json.utf8))
    }

    private func theme(_ json: String) throws -> Theme {
        Theme(definition: try decode(json).first, override: nil)
    }

    private func same(_ a: [NSColor], _ b: [NSColor], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.map(\.hexString), b.map(\.hexString), file: file, line: line)
    }

    // MARK: Material keys

    func testThemeItemReadsMaterialGradientsAndNumbers() throws {
        let t = try theme("""
        [{ "type": "theme", "material": "liquidGlass", "buttonGradient": ["#FF000080", "#00FF0040"],
           "borderGradient": ["#FFFFFF"], "backgroundGradient": ["#111111", "#222222", "#333333"], "backgroundAngle": 0,
           "highlight": 0.4, "shadow": 0.2, "buttonOpacity": 0.5 }]
        """)
        XCTAssertEqual(t.material, "liquidGlass")
        XCTAssertEqual(t.buttonGradient?.map(\.hexString), ["#FF000080", "#00FF0040"])
        XCTAssertEqual(t.borderGradient?.count, 1)
        XCTAssertEqual(t.backgroundGradient?.count, 3)
        XCTAssertEqual(t.backgroundAngle, 0)
        XCTAssertEqual(t.highlight, 0.4)
        XCTAssertEqual(t.shadow, 0.2)
        XCTAssertEqual(t.buttonOpacity, 0.5)
        XCTAssertTrue(t.isDark)
    }

    func testMaterialNameIgnoresCaseAndSeparators() {
        XCTAssertEqual(ThemeMaterial(name: "liquid-glass"), .liquidGlass)
        XCTAssertEqual(ThemeMaterial(name: "LiquidGlass"), .liquidGlass)
        XCTAssertEqual(ThemeMaterial(name: "frosted"), .frosted)
        XCTAssertNil(ThemeMaterial(name: "velvet"))
        XCTAssertNil(ThemeMaterial(name: nil))
    }

    func testThemeKeyWinsOverMaterialShortcut() throws {
        let t = try theme("""
        [{ "type": "theme", "material": "liquidGlass", "buttonGradient": ["#FF0000"], "cornerRadius": 4 }]
        """)
        let m = try XCTUnwrap(ButtonMaterial.resolve(item: Self.noKeys, theme: t.materialKeys, dark: t.isDark))
        let preset = ThemeMaterial.liquidGlass.preset(dark: true)
        XCTAssertEqual(m.kind, .liquidGlass)
        same(m.fill, ["#FF0000".hexColor!])
        same(m.border, preset.border)
        XCTAssertEqual(m.cornerRadius, 4)
        XCTAssertEqual(m.highlight, preset.highlight)
        XCTAssertEqual(m.shadow, preset.shadow)
        XCTAssertEqual(m.inset, preset.inset)
    }

    func testItemMaterialReplacesTheThemesLook() throws {
        let t = try theme("""
        [{ "type": "theme", "material": "liquidGlass", "borderGradient": ["#0000FF"], "highlight": 0.9 }]
        """)
        let items = try decode("""
        [{ "type": "staticButton", "title": "a", "material": "outline" },
         { "type": "staticButton", "title": "b", "material": "outline", "borderColor": "#00FF00" }]
        """)
        let outline = try XCTUnwrap(ItemStyle(definition: items[0], theme: t).material(drawsBody: true))
        XCTAssertEqual(outline.kind, .outline)
        XCTAssertTrue(outline.fill.isEmpty)
        same(outline.border, ThemeMaterial.outline.preset(dark: true).border)
        XCTAssertEqual(outline.highlight, 0, "the item's material replaces the theme's highlight")
        let green = try XCTUnwrap(ItemStyle(definition: items[1], theme: t).material(drawsBody: true))
        same(green.border, ["#00FF00".hexColor!])
    }

    func testItemKeyWinsOverEverything() throws {
        let t = try theme(##"[{ "type": "theme", "material": "frosted", "shadow": 0.8 }]"##)
        let item = try decode(##"[{ "type": "staticButton", "title": "a", "shadow": 0.1, "background": "#FF9500" }]"##)[0]
        let m = try XCTUnwrap(ItemStyle(definition: item, theme: t).material(drawsBody: true))
        XCTAssertEqual(m.shadow, 0.1)
        same(m.fill, ["#FF9500".hexColor!])
    }

    func testOldThemesKeepTheOldDrawing() throws {
        let solid = try theme(##"[{ "type": "theme", "buttonBackground": "#333333", "borderColor": "#FFFFFF", "cornerRadius": 9 }]"##)
        XCTAssertNil(ButtonMaterial.resolve(item: Self.noKeys, theme: solid.materialKeys, dark: true))
        let native = try theme(##"[{ "type": "theme", "material": "native", "highlight": 1 }]"##)
        XCTAssertNil(ButtonMaterial.resolve(item: Self.noKeys, theme: native.materialKeys, dark: true))
        let glass = try theme(##"[{ "type": "theme", "material": "liquidGlass" }]"##)
        XCTAssertNil(ButtonMaterial.resolve(item: Self.noKeys, theme: glass.materialKeys, dark: true, palco: true))
        // A solid theme with a gradient needs the renderer.
        let gradient = try theme(##"[{ "type": "theme", "buttonGradient": ["#444444", "#222222"] }]"##)
        XCTAssertEqual(ButtonMaterial.resolve(item: Self.noKeys, theme: gradient.materialKeys, dark: true)?.kind, .solid)
    }

    func testBorderlessItemsStayBorderless() throws {
        let t = try theme(##"[{ "type": "theme", "material": "liquidGlass" }]"##)
        let items = try decode("""
        [{ "type": "staticButton", "title": "a", "bordered": false },
         { "type": "staticButton", "title": "b" }]
        """)
        XCTAssertNil(ItemStyle(definition: items[0], theme: t).material(drawsBody: true))
        XCTAssertNil(ItemStyle(definition: items[1], theme: t).material(drawsBody: false))
        XCTAssertNotNil(ItemStyle(definition: items[1], theme: t).material(drawsBody: true))
    }

    func testUnitKeysAreClamped() throws {
        let t = try theme(##"[{ "type": "theme", "material": "liquidGlass", "highlight": 2, "shadow": -1, "buttonOpacity": 7 }]"##)
        let m = try XCTUnwrap(ButtonMaterial.resolve(item: Self.noKeys, theme: t.materialKeys, dark: true))
        XCTAssertEqual(m.highlight, 1)
        XCTAssertEqual(m.shadow, 0)
        XCTAssertEqual(m.opacity, 1)
    }

    func testMaterialDefaultsFillOnlyWhatTheThemeLeavesOut() throws {
        let native = try theme(##"[{ "type": "theme", "material": "native" }]"##)
        XCTAssertEqual(native.barBackground?.hexString, "#000000")
        XCTAssertEqual(native.textColor?.hexString, "#FFFFFF")
        let glass = try theme(##"[{ "type": "theme", "material": "liquidGlass" }]"##)
        XCTAssertNotNil(glass.backgroundGradient, "glass needs something behind it")
        let light = try theme(##"[{ "type": "theme", "material": "liquidGlass", "background": "#EEF1F6", "iconColor": "#FF0000" }]"##)
        XCTAssertFalse(light.isDark)
        XCTAssertNil(light.backgroundGradient)
        XCTAssertLessThan(ColorMath.luminance(try XCTUnwrap(light.textColor)), 0.3, "dark ink on a light bar")
        XCTAssertEqual(light.iconColor?.hexString, "#FF0000", "a written key is never replaced")
        let lightGlass = try XCTUnwrap(ButtonMaterial.resolve(item: Self.noKeys, theme: light.materialKeys, dark: light.isDark))
        same(lightGlass.fill, ThemeMaterial.liquidGlass.preset(dark: false).fill)
    }

    func testGradientAngle() {
        let down = GradientGeometry.points(angle: 90)
        XCTAssertEqual(down.start.x, 0.5, accuracy: 0.001)
        XCTAssertEqual(down.start.y, 1, accuracy: 0.001)
        XCTAssertEqual(down.end.y, 0, accuracy: 0.001)
        let right = GradientGeometry.points(angle: 0)
        XCTAssertEqual(right.start.x, 0, accuracy: 0.001)
        XCTAssertEqual(right.end.x, 1, accuracy: 0.001)
        XCTAssertEqual(right.start.y, 0.5, accuracy: 0.001)
    }

    func testBodyFloatsInsideTheSlot() {
        let glass = ButtonMaterial.resolve(item: Self.noKeys, theme: MaterialKeys(material: .liquidGlass, gradient: nil, background: nil,
                                                                                 borderGradient: nil, borderColor: nil, borderWidth: nil,
                                                                                 cornerRadius: nil, highlight: nil, shadow: nil, opacity: nil),
                                           dark: true)
        let body = glass!.body(in: NSRect(x: 0, y: 0, width: 80, height: 30))
        XCTAssertEqual(body.height, 26)
        XCTAssertEqual(glass!.radius(for: body), 13, "a capsule, never past it")
    }

    // MARK: Effects

    func testEffectDefaults() throws {
        let item = try decode(##"[{ "type": "theme", "effect": { "type": "aurora" } }]"##)[0]
        let effect = try XCTUnwrap(item.effect)
        XCTAssertEqual(effect.kind, .aurora)
        XCTAssertEqual(effect.colors.count, 7)
        same(effect.colors, BarEffect.defaultColors)
        XCTAssertEqual(effect.speed, 1)
        XCTAssertEqual(effect.intensity, 0.7)
        XCTAssertEqual(effect.target, .background)
        XCTAssertTrue(effect.isActive)
    }

    func testEffectLimits() throws {
        let items = try decode("""
        [{ "type": "staticButton", "effect": { "type": "wave", "speed": 10, "intensity": 1.5, "colors": ["nope", "#12"] } },
         { "type": "staticButton", "effect": { "type": "Breathing", "speed": 0.1, "intensity": -0.2, "colors": ["#FF0000"], "target": "TEXT" } },
         { "type": "staticButton", "effect": { "type": "chase", "target": "sideways" } }]
        """)
        let fast = try XCTUnwrap(items[0].effect)
        XCTAssertEqual(fast.speed, 4)
        XCTAssertEqual(fast.intensity, 1)
        XCTAssertEqual(fast.colors.count, 7, "no valid colour: the rainbow")
        let slow = try XCTUnwrap(items[1].effect)
        XCTAssertEqual(slow.kind, .breathing)
        XCTAssertEqual(slow.speed, 0.25)
        XCTAssertEqual(slow.intensity, 0)
        XCTAssertFalse(slow.isActive)
        same(slow.colors, ["#FF0000".hexColor!])
        XCTAssertEqual(slow.target, .text)
        XCTAssertEqual(items[2].effect?.target, .background, "an unknown target falls back to the bar")
    }

    func testEffectStringShorthand() throws {
        let items = try decode("""
        [{ "type": "staticButton", "effect": "starlight" },
         { "type": "staticButton", "effect": "sparkles" },
         { "type": "staticButton", "effect": "none" }]
        """)
        XCTAssertEqual(items[0].effect?.kind, .starlight)
        XCTAssertEqual(items[0].effect?.speed, 1)
        XCTAssertEqual(items[1].effect?.kind, BarEffect.Kind.none)
        XCTAssertEqual(items[2].effect?.kind, BarEffect.Kind.none)
    }

    func testEffectNoneOnAnItemTurnsTheThemesOff() throws {
        let t = try theme(##"[{ "type": "theme", "material": "outline", "effect": { "type": "spectrum", "target": "borders" } }]"##)
        let items = try decode("""
        [{ "type": "staticButton", "title": "off", "effect": "none" },
         { "type": "staticButton", "title": "plain" },
         { "type": "staticButton", "title": "own", "effect": { "type": "reactive", "target": "background" } }]
        """)
        XCTAssertNil(ItemStyle(definition: items[0], theme: t).effect)
        XCTAssertEqual(ItemStyle(definition: items[1], theme: t).effect?.kind, .spectrum)
        let own = try XCTUnwrap(ItemStyle(definition: items[2], theme: t).effect)
        XCTAssertEqual(own.kind, .reactive)
        XCTAssertEqual(own.target, .buttons, "on an item, background means its own fill")
        // A bar-wide effect is not drawn again on every button.
        let bar = try theme(##"[{ "type": "theme", "effect": { "type": "aurora", "target": "background" } }]"##)
        XCTAssertNil(ItemStyle(definition: items[1], theme: bar).effect)
    }

    func testThemeFileReadsEveryNewKey() {
        var t = Theme()
        t.fill(from: [
            "material": "frosted",
            "buttonGradient": ["#FFFFFF33", "#FFFFFF11", 4],
            "backgroundGradient": ["#000000", "#101010"],
            "backgroundAngle": 45,
            "highlight": 0.3,
            "effect": ["type": "chase", "colors": ["#00FFAA"], "speed": 2, "intensity": 0.5, "target": "borders"],
        ])
        XCTAssertEqual(t.material, "frosted")
        XCTAssertEqual(t.buttonGradient?.count, 2, "a value that is not a colour is skipped")
        XCTAssertEqual(t.backgroundAngle, 45)
        XCTAssertEqual(t.highlight, 0.3)
        XCTAssertEqual(t.effect, BarEffect(kind: .chase, colors: ["#00FFAA".hexColor!], speed: 2, intensity: 0.5, target: .borders))
    }

    func testNewThemeFromCurrentKeepsMaterialAndEffect() throws {
        var t = Theme()
        t.material = "liquidGlass"
        t.backgroundGradient = ["#101020", "#000000"].compactMap(\.hexColor)
        t.effect = BarEffect(kind: .wave, colors: ["#FF0000", "#0000FF"].compactMap(\.hexColor), speed: 1.5, intensity: 0.4, target: .buttons)
        let text = t.fileContents(name: "Mine")
        let dict = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        var back = Theme()
        back.fill(from: dict)
        XCTAssertEqual(back.material, "liquidGlass")
        XCTAssertEqual(back.backgroundGradient?.map(\.hexString), ["#101020", "#000000"])
        XCTAssertEqual(back.effect, t.effect)
    }

    // MARK: Old presets keep working

    func testPalcoHighlightTextStillDecodes() throws {
        let item = try decode(##"[{ "type": "palco", "title": "acme.dev", "highlight": "acme", "dim": ".dev" }]"##)[0]
        guard case let .palco(title, highlight, dim) = item.type else { return XCTFail("not a palco item: \(item.type)") }
        XCTAssertEqual(title, "acme.dev")
        XCTAssertEqual(highlight, "acme")
        XCTAssertEqual(dim, ".dev")
        XCTAssertNil(item.number(.highlight))
    }

    func testWrongTypesAreSkippedNotFatal() throws {
        let item = try decode(##"[{ "type": "staticButton", "title": "x", "material": 5, "effect": 3, "buttonGradient": "red", "shadow": "soft" }]"##)[0]
        XCTAssertNil(item.text(.material))
        XCTAssertNil(item.effect)
        XCTAssertNil(item.colors(.buttonGradient))
        XCTAssertNil(item.number(.shadow))
        guard case let .staticButton(title) = item.type else { return XCTFail() }
        XCTAssertEqual(title, "x")
    }

    // MARK: Factory themes and the schema

    func testFactoryThemesOnlyUseSchemaKeys() throws {
        let schema = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(ThemeLibrary.schema.utf8)) as? [String: Any])
        let known = Set((schema["properties"] as? [String: Any] ?? [:]).keys)
        for name in ThemeLibrary.factoryOrder {
            let dict = try XCTUnwrap(ThemeLibrary.load(name), "\(name) does not parse")
            XCTAssertTrue(Set(dict.keys).isSubset(of: known), "\(name): unknown keys \(Set(dict.keys).subtracting(known))")
            XCTAssertNotNil(dict["description"] as? String, "\(name) has no description")
        }
        for name in ["native", "liquid-glass", "liquid-glass-light", "minimal", "rgb"] {
            XCTAssertNotNil(ThemeLibrary.factory[name], "missing factory theme \(name)")
        }
        var rgb = Theme()
        rgb.fill(from: try XCTUnwrap(ThemeLibrary.load("rgb")))
        XCTAssertEqual(rgb.effect?.kind, .spectrum)
        XCTAssertEqual(rgb.effect?.target, .borders)
    }

    func testEmbeddedSchemaMatchesTheDocs() throws {
        let docs = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("docs/theme.schema.json")
        guard let data = try? Data(contentsOf: docs) else { throw XCTSkip("docs/theme.schema.json is not next to the tests") }
        let file = try JSONSerialization.jsonObject(with: data) as? NSDictionary
        let embedded = try JSONSerialization.jsonObject(with: Data(ThemeLibrary.schema.utf8)) as? NSDictionary
        XCTAssertEqual(file, embedded, "ThemeLibrary.schema and docs/theme.schema.json differ")
    }

    // MARK: Theme fonts and inline icons

    func testFontFileUsesItsRegularFace() throws {
        let path = "/System/Library/Fonts/SFNS.ttf"
        guard FileManager.default.fileExists(atPath: path) else { throw XCTSkip("no SFNS.ttf on this Mac") }
        let font = try XCTUnwrap(ThemeFont.font(path, size: 15, weight: 400))
        let traits = CTFontCopyTraits(font) as? [String: Any]
        let width = (traits?[kCTFontWidthTrait as String] as? NSNumber)?.doubleValue ?? 0
        XCTAssertEqual(width, 0, accuracy: 0.05, "the expanded instance was picked")
        let sample = "Docs 16:30"
        let measured = (sample as NSString).size(withAttributes: [.font: font]).width
        let system = (sample as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 15)]).width
        XCTAssertEqual(measured, system, accuracy: system * 0.12)
    }

    func testInlineIconsTakeTheThemesColour() throws {
        guard IconLibrary.image(named: "timer") != nil else { throw XCTSkip("icon assets not in the test host") }
        let saved = Theme.current
        defer { Theme.current = saved }
        Theme.current = Theme()
        Theme.current.iconColor = .black
        let title = IconLibrary.title(icon: "timer", fallbackText: "x", text: " 25:00")
        let attachment = try XCTUnwrap(title.attribute(.attachment, at: 0, effectiveRange: nil) as? NSTextAttachment)
        XCTAssertLessThan(try XCTUnwrap(Self.inkLightness(attachment.image)), 0.2, "a white icon vanishes on a light bar")
        // A button repaints them in its own colour.
        let painted = NSMutableAttributedString(attributedString: title)
        IconLibrary.repaintInlineIcons(in: painted, color: .white)
        let repainted = try XCTUnwrap(painted.attribute(.attachment, at: 0, effectiveRange: nil) as? NSTextAttachment)
        XCTAssertGreaterThan(try XCTUnwrap(Self.inkLightness(repainted.image)), 0.8)
    }

    /// Average lightness of the visible pixels of an image.
    private static func inkLightness(_ image: NSImage?) -> CGFloat? {
        guard let image = image else { return nil }
        let side = 24
        guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let data = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        var sum: CGFloat = 0, weight: CGFloat = 0
        for i in 0 ..< side * side {
            let a = CGFloat(data[i * 4 + 3]) / 255
            guard a > 0.2 else { continue }
            sum += CGFloat(data[i * 4]) / 255 / a
            weight += 1
        }
        return weight > 0 ? sum / weight : nil
    }

    private static let noKeys = MaterialKeys(material: nil, gradient: nil, background: nil, borderGradient: nil, borderColor: nil,
                                             borderWidth: nil, cornerRadius: nil, highlight: nil, shadow: nil, opacity: nil)
}

final class GroupStyleTests: XCTestCase {
    /// MTMR #189: "bordered": false on a group with a title was ignored, since the system's button kept its background.
    func testABorderlessGroupIsDrawnAsToquesOwnButton() throws {
        let items = try JSONDecoder().decode([BarItemDefinition].self, from: Data(#"""
        [{"type": "group", "title": "Apps", "bordered": false, "items": []}, {"type": "group", "title": "Apps", "items": []}]
        """#.utf8))
        let plain = Theme()
        XCTAssertTrue(ItemStyle(definition: items[0], theme: plain).stylesGroup)
        XCTAssertFalse(ItemStyle(definition: items[1], theme: plain).stylesGroup, "no style: the system's button, as before")
    }

    /// MTMR #350: an icon group without a theme style kept its own 32 points.
    func testAGroupKeepsThePresetsWidth() {
        for showsIcon in [true, false] {
            let group = GroupBarItem(identifier: .init("width-\(showsIcon)"), items: [], showsIcon: showsIcon) { _, _ in nil }
            group.width = 150
            group.iconImage = IconLibrary.image(named: "app-grid") // the controller sets it after the width
            group.collapsedRepresentationLabel = "Apps"
            XCTAssertEqual(group.collapsedRepresentation.fittingSize.width, 150, "icon: \(showsIcon)")

            group.applyStyle(width: nil) { $0.backgroundColor = .red }
            XCTAssertEqual(group.collapsedRepresentation.fittingSize.width, 150, "styled, icon: \(showsIcon)")
        }
        let plain = GroupBarItem(identifier: .init("no-width"), items: [], showsIcon: true) { _, _ in nil }
        XCTAssertEqual(plain.collapsedRepresentation.fittingSize.width, 32, "no width in the preset: as before")
    }
}
