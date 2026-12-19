// Materials: what a button body is made of.
//
// `"material"` is a shortcut for a coherent set of look keys (fill, outline, light line, shadow, corners).
// Any of those keys written in the theme wins over the shortcut, and an item's own keys win over the theme:
//
//     item key  >  item material (when the item names one)  >  theme key  >  theme material  >  default
//
// `solid` with none of the new keys keeps the look Toque always had (system bezel, or a layer ring when the
// theme sets an outline or corners), so older themes draw exactly as before. `native` is Apple's own bezel.
// Every other material is drawn by `MaterialRenderer` inside the button's `draw(_:)`, so the title and the
// icon stay on top and the preview in the Customizer draws the same thing.

import AppKit

enum ThemeMaterial: String, CaseIterable {
    case solid, native, liquidGlass, frosted, outline, flat

    /// Case and separators do not matter: "liquidGlass", "liquid-glass" and "LiquidGlass" are the same.
    init?(name: String?) {
        guard let name = name else { return nil }
        let folded = name.lowercased().filter { $0.isLetter }
        guard let match = Self.allCases.first(where: { $0.rawValue.lowercased() == folded }) else { return nil }
        self = match
    }

    /// The keys the shortcut turns on, for a dark or a light bar.
    func preset(dark: Bool) -> MaterialPreset {
        let white = NSColor.white, black = NSColor.black
        switch self {
        case .solid, .native:
            // Native never reaches the renderer (it keeps the system bezel); solid only with explicit keys.
            return MaterialPreset(fill: [], border: [], borderWidth: 2, cornerRadius: 8, highlight: 0, shadow: 0, inset: 0)
        case .liquidGlass:
            // Mostly clear: the light lives on the rim (bright on top, a weaker catch-light along the bottom),
            // the middle lets the bar show through.
            return dark
                ? MaterialPreset(fill: [white.withAlphaComponent(0.09), white.withAlphaComponent(0.025), white.withAlphaComponent(0.06)],
                                 border: [white.withAlphaComponent(0.34), white.withAlphaComponent(0.1), white.withAlphaComponent(0.2)],
                                 borderWidth: 0.75, cornerRadius: 13, highlight: 0.8, shadow: 0.3, inset: 2)
                : MaterialPreset(fill: [white.withAlphaComponent(0.58), white.withAlphaComponent(0.24), white.withAlphaComponent(0.4)],
                                 border: [white.withAlphaComponent(0.95), white.withAlphaComponent(0.4), black.withAlphaComponent(0.12)],
                                 borderWidth: 0.75, cornerRadius: 13, highlight: 1, shadow: 0.24, inset: 2)
        case .frosted:
            return dark
                ? MaterialPreset(fill: [white.withAlphaComponent(0.22), white.withAlphaComponent(0.15)],
                                 border: [white.withAlphaComponent(0.20), white.withAlphaComponent(0.08)],
                                 borderWidth: 0.75, cornerRadius: 9, highlight: 0.22, shadow: 0.2, inset: 2)
                : MaterialPreset(fill: [white.withAlphaComponent(0.66), white.withAlphaComponent(0.54)],
                                 border: [white.withAlphaComponent(0.8), black.withAlphaComponent(0.05)],
                                 borderWidth: 0.75, cornerRadius: 9, highlight: 0.3, shadow: 0.12, inset: 2)
        case .outline:
            return MaterialPreset(fill: [], border: [dark ? white.withAlphaComponent(0.38) : black.withAlphaComponent(0.28)],
                                  borderWidth: 1, cornerRadius: 8, highlight: 0, shadow: 0, inset: 1.5)
        case .flat:
            return MaterialPreset(fill: [dark ? white.withAlphaComponent(0.13) : black.withAlphaComponent(0.07)], border: [],
                                  borderWidth: 0, cornerRadius: 7, highlight: 0, shadow: 0, inset: 0)
        }
    }
}

/// The look keys a material turns on. Every value is set, so an item's own material fully replaces the
/// theme's (an outline item in a glass theme has no glass fill).
struct MaterialPreset {
    var fill: [NSColor]
    var border: [NSColor]
    var borderWidth: CGFloat
    var cornerRadius: CGFloat
    var highlight: CGFloat
    var shadow: CGFloat
    var inset: CGFloat
}

/// The look keys written by hand, in the theme or on one item.
struct MaterialKeys {
    var material: ThemeMaterial?
    /// buttonGradient, or buttonBackground (on an item also its own background) as a one-colour fill.
    var fill: [NSColor]?
    /// borderGradient, or borderColor as a one-colour outline.
    var border: [NSColor]?
    var borderWidth: CGFloat?
    var cornerRadius: CGFloat?
    var highlight: CGFloat?
    var shadow: CGFloat?
    var opacity: CGFloat?
    /// Whether a key exists that the old drawing cannot show (gradients, light line, shadow, opacity).
    var needsRenderer: Bool

    init(material: ThemeMaterial?, gradient: [NSColor]?, background: NSColor?, borderGradient: [NSColor]?, borderColor: NSColor?,
         borderWidth: CGFloat?, cornerRadius: CGFloat?, highlight: CGFloat?, shadow: CGFloat?, opacity: CGFloat?) {
        self.material = material
        fill = gradient.flatMap { $0.isEmpty ? nil : $0 } ?? background.map { [$0] }
        border = borderGradient.flatMap { $0.isEmpty ? nil : $0 } ?? borderColor.map { [$0] }
        self.borderWidth = borderWidth
        self.cornerRadius = cornerRadius
        self.highlight = highlight.map(MaterialKeys.unit)
        self.shadow = shadow.map(MaterialKeys.unit)
        self.opacity = opacity.map(MaterialKeys.unit)
        needsRenderer = (gradient?.isEmpty == false) || (borderGradient?.isEmpty == false) || highlight != nil || shadow != nil || opacity != nil
    }

    static func unit(_ value: CGFloat) -> CGFloat { min(1, max(0, value.isFinite ? value : 0)) }
}

/// A button body after the item, the theme and the material shortcut are merged.
struct ButtonMaterial: Equatable {
    var kind: ThemeMaterial
    /// Top to bottom; empty draws no fill.
    var fill: [NSColor]
    /// Top to bottom; empty draws no outline.
    var border: [NSColor]
    var borderWidth: CGFloat
    var cornerRadius: CGFloat
    /// 0...1: the specular line along the inner top edge and the soft sheen under it.
    var highlight: CGFloat
    /// 0...1: the soft shadow under the body, drawn outside it only (glass stays clear).
    var shadow: CGFloat
    /// 0...1: multiplies the fill.
    var opacity: CGFloat
    /// The body floats this far from the top and bottom of the 30 pt slot (room for the shadow and the rim).
    var inset: CGFloat
    /// The bar behind is dark: decides the colour of the press overlay.
    var dark: Bool

    /// Merges the item's keys, its material, the theme's keys and the theme's material. Nil: keep the old
    /// drawing (Palco, native, or a plain solid theme without the new keys).
    static func resolve(item: MaterialKeys, theme: MaterialKeys, dark: Bool, palco: Bool = false) -> ButtonMaterial? {
        guard !palco else { return nil }
        let kind = item.material ?? theme.material ?? .solid
        if kind == .native { return nil }
        if kind == .solid, !item.needsRenderer, !theme.needsRenderer { return nil }
        let own = item.material?.preset(dark: dark)
        let base = (theme.material ?? .solid).preset(dark: dark)
        func pick<T>(_ mine: T?, _ ownPreset: T?, _ themes: T?, _ themePreset: T) -> T {
            if let mine = mine { return mine }
            if let ownPreset = ownPreset { return ownPreset }
            return themes ?? themePreset
        }
        let border = pick(item.border, own?.border, theme.border, base.border)
        var width = pick(item.borderWidth, own?.borderWidth, theme.borderWidth, base.borderWidth)
        if border.isEmpty { width = 0 }
        return ButtonMaterial(
            kind: kind,
            fill: pick(item.fill, own?.fill, theme.fill, base.fill),
            border: border,
            borderWidth: min(6, max(0, width)),
            cornerRadius: max(0, pick(item.cornerRadius, own?.cornerRadius, theme.cornerRadius, base.cornerRadius)),
            highlight: pick(item.highlight, own?.highlight, theme.highlight, base.highlight),
            shadow: pick(item.shadow, own?.shadow, theme.shadow, base.shadow),
            opacity: item.opacity ?? theme.opacity ?? 1,
            inset: own?.inset ?? base.inset,
            dark: dark
        )
    }

    /// Side margin of the body: a little air between neighbouring glass buttons.
    var sideInset: CGFloat { inset > 0 ? 1.5 : 0 }

    /// The body inside a button of `bounds`.
    func body(in bounds: NSRect) -> NSRect {
        bounds.insetBy(dx: min(sideInset, bounds.width / 4), dy: min(inset, bounds.height / 4))
    }

    /// Corners never round past a capsule.
    func radius(for body: NSRect) -> CGFloat { min(cornerRadius, body.height / 2, body.width / 2) }
}

// MARK: - Drawing

enum MaterialRenderer {
    /// Draws the body in the current graphics context: shadow (outside the body only), fill, sheen, the light
    /// line along the inner top edge, the outline and, while pressed, a light overlay. Gradients run top to
    /// bottom whatever the view's flipping.
    static func draw(_ m: ButtonMaterial, in bounds: NSRect, flipped: Bool, pressed: Bool) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let body = m.body(in: bounds)
        guard body.width > 1, body.height > 1 else { return }
        let r = m.radius(for: body)
        let path = CGPath(roundedRect: body, cornerWidth: r, cornerHeight: r, transform: nil)
        // In view coordinates the top is maxY unless the view is flipped.
        let top = CGPoint(x: body.midX, y: flipped ? body.minY : body.maxY)
        let bottom = CGPoint(x: body.midX, y: flipped ? body.maxY : body.minY)

        if m.shadow > 0 {
            ctx.saveGState()
            let outside = CGMutablePath()
            outside.addRect(bounds.insetBy(dx: -8, dy: -8))
            outside.addPath(path)
            ctx.addPath(outside)
            ctx.clip(using: .evenOdd)
            ctx.setShadow(offset: CGSize(width: 0, height: flipped ? 1 : -1), blur: 2.6,
                          color: NSColor.black.withAlphaComponent(0.55 * m.shadow).cgColor)
            ctx.addPath(path)
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillPath()
            ctx.restoreGState()
        }

        if !m.fill.isEmpty {
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            let colors = m.fill.map { $0.withAlphaComponent($0.alphaComponent * m.opacity) }
            fill(ctx, colors: colors, from: top, to: bottom, rect: body)
            ctx.restoreGState()
        }

        if m.highlight > 0 {
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            // A soft sheen in the upper half: the body reads curved, not flat.
            let sheenEnd = CGPoint(x: body.midX, y: flipped ? body.minY + body.height * 0.55 : body.maxY - body.height * 0.55)
            let sheen = [NSColor.white.withAlphaComponent(0.16 * m.highlight), NSColor.white.withAlphaComponent(0)]
            fill(ctx, colors: sheen, from: top, to: sheenEnd, rect: body)
            ctx.restoreGState()

            // The light line: a hairline ring just inside the body, bright at the top, gone by mid-height and
            // back, weaker, along the bottom (light bending through the glass).
            let lineWidth: CGFloat = 0.75
            let inner = body.insetBy(dx: m.borderWidth + lineWidth / 2, dy: m.borderWidth + lineWidth / 2)
            if inner.width > 2, inner.height > 2 {
                let ir = max(0, r - m.borderWidth - lineWidth / 2)
                ctx.saveGState()
                ctx.addPath(CGPath(roundedRect: inner, cornerWidth: ir, cornerHeight: ir, transform: nil))
                ctx.setLineWidth(lineWidth)
                ctx.replacePathWithStrokedPath()
                ctx.clip()
                let h = m.highlight
                if m.kind == .liquidGlass {
                    // Glass catches the light at two corners: a bright arc over the top left and a softer one
                    // under the bottom right, fading along the rim.
                    let reach = max(body.height * 1.6, min(body.width * 0.62, 70))
                    let topLeft = CGPoint(x: body.minX + r * 0.9, y: top.y)
                    let bottomRight = CGPoint(x: body.maxX - r * 0.9, y: bottom.y)
                    spot(ctx, at: topLeft, radius: reach, colors: [NSColor.white.withAlphaComponent(h), NSColor.white.withAlphaComponent(0.35 * h),
                                                                   NSColor.white.withAlphaComponent(0)])
                    spot(ctx, at: bottomRight, radius: reach * 0.8, colors: [NSColor.white.withAlphaComponent(0.55 * h),
                                                                             NSColor.white.withAlphaComponent(0.15 * h), NSColor.white.withAlphaComponent(0)])
                } else {
                    let line = [NSColor.white.withAlphaComponent(0.95 * h), NSColor.white.withAlphaComponent(0.2 * h),
                                NSColor.white.withAlphaComponent(0), NSColor.white.withAlphaComponent(0), NSColor.white.withAlphaComponent(0.32 * h)]
                    fill(ctx, colors: line, from: top, to: bottom, rect: body, locations: [0, 0.24, 0.45, 0.68, 1])
                }
                ctx.restoreGState()
            }
        }

        if !m.border.isEmpty, m.borderWidth > 0 {
            let w = m.borderWidth
            let ring = body.insetBy(dx: w / 2, dy: w / 2)
            let rr = max(0, r - w / 2)
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: ring, cornerWidth: rr, cornerHeight: rr, transform: nil))
            ctx.setLineWidth(w)
            ctx.replacePathWithStrokedPath()
            ctx.clip()
            fill(ctx, colors: m.border, from: top, to: bottom, rect: body)
            ctx.restoreGState()
        }

        if pressed {
            ctx.saveGState()
            ctx.addPath(path)
            ctx.setFillColor((m.dark ? NSColor.white.withAlphaComponent(0.16) : NSColor.black.withAlphaComponent(0.08)).cgColor)
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    /// A round glow of `colors` from `center` out to `radius`, inside the current clip.
    private static func spot(_ ctx: CGContext, at center: CGPoint, radius: CGFloat, colors: [NSColor]) {
        let cg = colors.compactMap { $0.usingColorSpace(.sRGB)?.cgColor }
        guard let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: cg as CFArray, locations: [0, 0.45, 1]) else { return }
        ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }

    /// One colour fills flat; more run as an even linear gradient from `start` to `end`.
    private static func fill(_ ctx: CGContext, colors: [NSColor], from start: CGPoint, to end: CGPoint, rect: CGRect,
                             locations: [CGFloat]? = nil) {
        let cg = colors.compactMap { $0.usingColorSpace(.sRGB)?.cgColor ?? $0.cgColor }
        guard let first = cg.first else { return }
        let stops = locations?.count == cg.count ? locations : nil
        guard cg.count > 1, let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: cg as CFArray, locations: stops) else {
            ctx.setFillColor(first)
            ctx.fill(rect)
            return
        }
        ctx.drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}

// MARK: - Bar background

extension Theme {
    /// The bar is dark (or has no colour, like the black Touch Bar): decides the material presets.
    var isDark: Bool {
        let colors = backgroundGradient ?? barBackground.map { [$0] } ?? []
        guard !colors.isEmpty else { return true }
        let average = colors.reduce(CGFloat(0)) { $0 + ColorMath.luminance($1) } / CGFloat(colors.count)
        return average < 0.45
    }

    /// The material shortcut fills in the colours the theme leaves out: native is black with white ink; glass
    /// gets a soft gradient to show through it when the theme names no background; on a light bar every
    /// drawn material gets dark ink. Keys written in the theme are never touched.
    mutating func applyMaterialDefaults() {
        guard let kind = ThemeMaterial(name: material) else { return }
        switch kind {
        case .native:
            if barBackground == nil, backgroundGradient == nil { barBackground = .black }
            textColor = textColor ?? .white
            iconColor = iconColor ?? .white
        case .liquidGlass:
            if barBackground == nil, backgroundGradient == nil {
                backgroundGradient = ["#1B2034", "#0B0C14"].compactMap(\.hexColor)
                backgroundAngle = backgroundAngle ?? 0
            }
        default:
            break
        }
        if kind != .solid, kind != .native, !isDark {
            let ink = NSColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1)
            textColor = textColor ?? ink
            iconColor = iconColor ?? ink
        }
    }

    /// The colour behind everything: the background, or the middle of the gradient. The bar on screen paints
    /// its frame with it.
    var housingColor: NSColor? {
        if let gradient = backgroundGradient, !gradient.isEmpty { return ColorMath.average(gradient) }
        return barBackground
    }

    /// The theme's look keys, as written.
    var materialKeys: MaterialKeys {
        MaterialKeys(material: ThemeMaterial(name: material), gradient: buttonGradient, background: buttonBackground,
                     borderGradient: borderGradient, borderColor: borderColor, borderWidth: borderWidth, cornerRadius: cornerRadius,
                     highlight: highlight, shadow: shadow, opacity: buttonOpacity)
    }
}

/// Start and end of a gradient at `angle` degrees (0 = left to right, 90 = top to bottom), in the unit square
/// of a layer whose y grows upwards (CAGradientLayer on macOS).
enum GradientGeometry {
    static func points(angle degrees: CGFloat) -> (start: CGPoint, end: CGPoint) {
        let a = degrees * .pi / 180
        // Direction in screen terms (y down), then turned to y up.
        let dx = cos(a) / 2, dyDown = sin(a) / 2
        return (CGPoint(x: 0.5 - dx, y: 0.5 + dyDown), CGPoint(x: 0.5 + dx, y: 0.5 - dyDown))
    }
}

enum ColorMath {
    static func luminance(_ color: NSColor) -> CGFloat {
        guard let c = color.usingColorSpace(.sRGB) else { return 0 }
        func linear(_ v: CGFloat) -> CGFloat { v <= 0.039_28 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        let l = 0.2126 * linear(c.redComponent) + 0.7152 * linear(c.greenComponent) + 0.0722 * linear(c.blueComponent)
        // Perceived lightness (0...1) reads closer to how dark a bar looks than raw luminance does; a
        // translucent colour sits on the black Touch Bar.
        return pow(l, 1 / 2.2) * c.alphaComponent
    }

    static func average(_ colors: [NSColor]) -> NSColor {
        let rgb = colors.compactMap { $0.usingColorSpace(.sRGB) }
        guard !rgb.isEmpty else { return .black }
        let n = CGFloat(rgb.count)
        return NSColor(srgbRed: rgb.map(\.redComponent).reduce(0, +) / n, green: rgb.map(\.greenComponent).reduce(0, +) / n,
                       blue: rgb.map(\.blueComponent).reduce(0, +) / n, alpha: rgb.map(\.alphaComponent).reduce(0, +) / n)
    }
}
