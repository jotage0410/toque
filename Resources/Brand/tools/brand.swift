// Toque brand generator: app icon, menu bar glyph, logos and social preview, all from one geometry.
//
//   swift Resources/Brand/tools/brand.swift                 writes every asset into the repository
//   swift Resources/Brand/tools/brand.swift sheet <out.png> writes the contact sheet with the three concepts
//   swift Resources/Brand/tools/brand.swift social <out.png> writes only the social preview
//   swift Resources/Brand/tools/brand.swift preview <dir>   writes large proofs of the mark and wordmark
//
// Only AppKit, CoreGraphics and ImageIO. The wordmark is drawn from strokes, not from a font.

import AppKit
import ImageIO
import UniformTypeIdentifiers

typealias F = CGFloat

// MARK: - Locations

let toolsDir = URL(fileURLWithPath: #filePath).standardizedFileURL.deletingLastPathComponent()
let brandDir = toolsDir.deletingLastPathComponent()
let repoDir = brandDir.deletingLastPathComponent().deletingLastPathComponent()
let assetsDir = repoDir.appendingPathComponent("Toque/Assets.xcassets")

// MARK: - Colour

struct RGB {
    let r: F, g: F, b: F, a: F
    init(_ hex: UInt32, _ a: F = 1) {
        r = F((hex >> 16) & 0xFF) / 255
        g = F((hex >> 8) & 0xFF) / 255
        b = F(hex & 0xFF) / 255
        self.a = a
    }
    init(r: F, g: F, b: F, a: F) { self.r = r; self.g = g; self.b = b; self.a = a }
    var cg: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
    func alpha(_ v: F) -> RGB { RGB(r: r, g: g, b: b, a: v) }
    var hex: String {
        String(format: "#%02X%02X%02X", Int(round(r * 255)), Int(round(g * 255)), Int(round(b * 255)))
    }
}

enum Palette {
    static let ink = RGB(0x0E0F13)        // wordmark and bar on light backgrounds
    static let graphite = RGB(0x2A2C33)   // top of the icon tile
    static let night = RGB(0x101115)      // bottom of the icon tile, dark backgrounds
    static let paper = RGB(0xF6F4F0)      // bar and wordmark on dark backgrounds
    static let ember = RGB(0xFF6224)      // the touch: the dot, the highlight under the finger
    static let emberLight = RGB(0xFFA15C) // top of the dot
    static let mist = RGB(0x8C8F98)       // secondary text
    static let white = RGB(0xFFFFFF)
    static let black = RGB(0x000000)
}

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func gradient(_ stops: [(RGB, F)]) -> CGGradient {
    CGGradient(colorsSpace: sRGB, colors: stops.map { $0.0.cg } as CFArray, locations: stops.map { $0.1 })!
}

// MARK: - Canvas (y grows downwards, like SVG)

final class Canvas {
    let width: Int, height: Int
    let ctx: CGContext

    init(_ width: Int, _ height: Int) {
        self.width = width
        self.height = height
        ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.translateBy(x: 0, y: F(height))
        ctx.scaleBy(x: 1, y: -1)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high
    }

    var bounds: CGRect { CGRect(x: 0, y: 0, width: width, height: height) }

    func fill(_ rect: CGRect, _ c: RGB) {
        ctx.setFillColor(c.cg)
        ctx.fill(rect)
    }

    func fill(_ path: CGPath, _ c: RGB) {
        ctx.addPath(path)
        ctx.setFillColor(c.cg)
        ctx.fillPath()
    }

    func fill(_ path: CGPath, linear g: CGGradient, from a: CGPoint, to b: CGPoint) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    func radial(_ g: CGGradient, center: CGPoint, radius: F, clip: CGPath? = nil) {
        ctx.saveGState()
        if let clip { ctx.addPath(clip); ctx.clip() }
        ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius,
                               options: [])
        ctx.restoreGState()
    }

    /// Shadow offsets are in device space, where y grows upwards: `dy` here is "down" in pixels.
    func shadow(dy: F, blur: F, _ c: RGB) {
        ctx.setShadow(offset: CGSize(width: 0, height: -dy), blur: blur, color: c.cg)
    }

    func noShadow() { ctx.setShadow(offset: .zero, blur: 0, color: nil) }

    func draw(_ image: CGImage, in rect: CGRect, smooth: Bool = true) {
        ctx.saveGState()
        ctx.interpolationQuality = smooth ? .high : .none
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(origin: .zero, size: rect.size))
        ctx.restoreGState()
    }

    @discardableResult
    func text(_ s: String, at p: CGPoint, size: F, weight: NSFont.Weight = .regular, color: RGB,
              tracking: F = 0, align: NSTextAlignment = .left, mono: Bool = false) -> CGSize {
        let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight)
                        : NSFont.systemFont(ofSize: size, weight: weight)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(cgColor: color.cg)!,
            .kern: tracking,
        ]
        let str = NSAttributedString(string: s, attributes: attrs)
        let sz = str.size()
        var origin = p
        if align == .center { origin.x -= sz.width / 2 }
        if align == .right { origin.x -= sz.width }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        str.draw(at: origin)
        NSGraphicsContext.restoreGraphicsState()
        return sz
    }

    func image() -> CGImage { ctx.makeImage()! }

    func save(_ url: URL) { savePNG(image(), url) }
}

func savePNG(_ image: CGImage, _ url: URL) {
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) { fatalError("could not write \(url.path)") }
}

// MARK: - Path helpers

/// Appends a circular arc from angle a0 to a1 (radians, either direction) as cubic Béziers,
/// so the geometry is exact and identical in PNG and SVG.
func addArc(_ p: CGMutablePath, c: CGPoint, r: F, from a0: F, to a1: F) {
    let total = a1 - a0
    let n = max(1, Int(ceil(abs(total) / (F.pi / 2) - 1e-9)))
    let d = total / F(n)
    let k = 4.0 / 3.0 * tan(d / 4)
    let start = CGPoint(x: c.x + r * cos(a0), y: c.y + r * sin(a0))
    if p.isEmpty { p.move(to: start) } else if p.currentPoint != start { p.addLine(to: start) }
    for i in 0..<n {
        let a = a0 + d * F(i)
        let b = a + d
        let p0 = CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        let p3 = CGPoint(x: c.x + r * cos(b), y: c.y + r * sin(b))
        let c1 = CGPoint(x: p0.x - k * r * sin(a), y: p0.y + k * r * cos(a))
        let c2 = CGPoint(x: p3.x + k * r * sin(b), y: p3.y - k * r * cos(b))
        p.addCurve(to: p3, control1: c1, control2: c2)
    }
}

func circle(_ c: CGPoint, _ r: F) -> CGPath {
    let p = CGMutablePath()
    addArc(p, c: c, r: r, from: 0, to: 2 * F.pi)
    p.closeSubpath()
    return p
}

func stroke(_ centerline: CGPath, _ width: F) -> CGPath {
    centerline.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
}

func transformed(_ path: CGPath, _ t: CGAffineTransform) -> CGPath {
    var t = t
    return path.copy(using: &t)!
}

/// Apple's macOS 11+ tile is a continuous-curvature squircle. A superellipse with n = 5 meets the
/// 824/185.4 template within a pixel at 1024 and keeps the curvature continuous.
func squircle(_ r: CGRect, n: F = 5) -> CGPath {
    let p = CGMutablePath()
    let steps = 1440
    for i in 0..<steps {
        let t = F(i) / F(steps) * 2 * F.pi
        let c = cos(t), s = sin(t)
        let x = r.midX + r.width / 2 * copysign(pow(abs(c), 2 / n), c)
        let y = r.midY + r.height / 2 * copysign(pow(abs(s), 2 / n), s)
        if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
    }
    p.closeSubpath()
    return p
}

func lerp(_ a: F, _ b: F, _ t: F) -> F { a + (b - a) * t }

// MARK: - The mark: "Press" (concept 1, chosen)
//
// A bar that gives way under a fingertip and wraps around it. The bar is the Touch Bar; the dent is the
// springy press of the Elástica motion; the ember dot is the touch, the colour of the highlight under the finger.

struct PressMark {
    var t: F        // bar thickness
    var R: F        // dot radius
    var g: F        // gap between dot and bar
    var lift: F     // dot centre above the bar centreline
    var theta: F    // how far the bar wraps around the dot (degrees from the bottom)
    var D: F        // half width of the dent
    var L: F        // half length of the bar centreline
    var a1: F = 0.30 // handle leaving the wrap, as a share of the horizontal run
    var a2: F = 0.55 // handle leaving the flat part

    /// Optical masters: drawn for 256 px and up, and for 16 px; sizes in between interpolate.
    static let large = PressMark(t: 66, R: 84, g: 26, lift: 22, theta: 38, D: 285, L: 440)
    static let small = PressMark(t: 120, R: 135, g: 55, lift: 20, theta: 36, D: 420, L: 440)

    /// The logo: the bar as thick as the letters of the wordmark.
    static let logo = PressMark(t: 56, R: 84, g: 26, lift: 22, theta: 38, D: 285, L: 440)

    /// The app icon draws the bar a little heavier than the flat logo.
    static let icon = PressMark(t: 84, R: 94, g: 28, lift: 20, theta: 38, D: 290, L: 440)

    static func optical(_ px: F) -> PressMark {
        let s = min(1, max(0, (log2(px) - 4) / 4)) // 16 px -> 0, 256 px -> 1
        let a = small, b = icon
        return PressMark(t: lerp(a.t, b.t, s), R: lerp(a.R, b.R, s), g: lerp(a.g, b.g, s),
                         lift: lerp(a.lift, b.lift, s), theta: lerp(a.theta, b.theta, s), D: lerp(a.D, b.D, s),
                         L: lerp(a.L, b.L, s), a1: lerp(a.a1, b.a1, s), a2: lerp(a.a2, b.a2, s))
    }

    var dotCenter: CGPoint { CGPoint(x: 0, y: -lift) }

    var centerline: CGPath {
        let p = CGMutablePath()
        let th = theta * F.pi / 180
        let rb = R + g + t / 2
        let c = dotCenter
        // y grows downwards: angle pi/2 is straight down.
        let aL = F.pi / 2 + th, aR = F.pi / 2 - th
        let pl = CGPoint(x: c.x + rb * cos(aL), y: c.y + rb * sin(aL))
        let pr = CGPoint(x: c.x + rb * cos(aR), y: c.y + rb * sin(aR))
        let run = D - abs(pl.x)
        let k1 = a1 * run, k2 = a2 * run
        let tl = CGPoint(x: cos(th), y: sin(th))   // direction of travel at pl
        let tr = CGPoint(x: cos(th), y: -sin(th))  // direction of travel at pr
        p.move(to: CGPoint(x: -L, y: 0))
        p.addLine(to: CGPoint(x: -D, y: 0))
        p.addCurve(to: pl, control1: CGPoint(x: -D + k2, y: 0),
                   control2: CGPoint(x: pl.x - k1 * tl.x, y: pl.y - k1 * tl.y))
        addArc(p, c: c, r: rb, from: aL, to: aR)
        p.addCurve(to: CGPoint(x: D, y: 0), control1: CGPoint(x: pr.x + k1 * tr.x, y: pr.y + k1 * tr.y),
                   control2: CGPoint(x: D - k2, y: 0))
        p.addLine(to: CGPoint(x: L, y: 0))
        return p
    }

    var bar: CGPath { stroke(centerline, t) }
    var dot: CGPath { circle(dotCenter, R) }
    var bounds: CGRect { bar.boundingBoxOfPath.union(dot.boundingBoxOfPath) }
}

/// Scale and move a shape with `bounds` so it fits `width` and is centred on `center`.
func fit(_ bounds: CGRect, width: F, center: CGPoint) -> CGAffineTransform {
    let s = width / bounds.width
    return CGAffineTransform(translationX: center.x, y: center.y)
        .scaledBy(x: s, y: s)
        .translatedBy(x: -bounds.midX, y: -bounds.midY)
}

// MARK: - Wordmark "toque": monoline, round terminals, same stroke logic as the bar.
// Units: x-height 100, baseline at y = 0, y grows downwards.

struct Wordmark {
    var w: F = 17          // stroke weight
    var tracking: F = 0    // extra space between letters
    var withT = true       // concept 2 draws its own T

    private var e: F { w / 2 }

    func t(_ x: F) -> (CGPath, F) {
        let p = CGMutablePath()
        let xt = x + 22 + e
        let rf: F = 24
        // stem and foot
        p.move(to: CGPoint(x: xt, y: -128 + e))
        p.addLine(to: CGPoint(x: xt, y: -e - rf))
        addArc(p, c: CGPoint(x: xt + rf, y: -e - rf), r: rf, from: F.pi, to: F.pi / 2)
        p.addLine(to: CGPoint(x: xt + rf + 8, y: -e))
        // crossbar on the x-height
        p.move(to: CGPoint(x: xt - 22, y: -100 + e))
        p.addLine(to: CGPoint(x: xt + 32, y: -100 + e))
        return (p, xt + 32 + e - x)
    }

    func o(_ x: F) -> (CGPath, F) {
        let r = 52 - e
        let p = CGMutablePath()
        addArc(p, c: CGPoint(x: x + 52, y: -50), r: r, from: 0, to: 2 * F.pi)
        p.closeSubpath()
        return (p, 104)
    }

    func q(_ x: F) -> (CGPath, F) {
        let r = 52 - e
        let p = CGMutablePath()
        addArc(p, c: CGPoint(x: x + 52, y: -50), r: r, from: 0, to: 2 * F.pi)
        p.closeSubpath()
        p.move(to: CGPoint(x: x + 52 + r, y: -100 + e))
        p.addLine(to: CGPoint(x: x + 52 + r, y: 40 - e))
        return (p, 104)
    }

    func u(_ x: F) -> (CGPath, F) {
        let width: F = 98
        let x0 = x + e, x1 = x + width - e
        let r = (x1 - x0) / 2
        let cy = 2 - r - e
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x0, y: -100 + e))
        p.addLine(to: CGPoint(x: x0, y: cy))
        addArc(p, c: CGPoint(x: x0 + r, y: cy), r: r, from: F.pi, to: 0)
        p.addLine(to: CGPoint(x: x1, y: -100 + e))
        p.move(to: CGPoint(x: x1, y: cy))
        p.addLine(to: CGPoint(x: x1, y: -e))
        return (p, width)
    }

    func eGlyph(_ x: F) -> (CGPath, F) {
        let r = 52 - e
        let c = CGPoint(x: x + 52, y: -50)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: c.x - r, y: c.y))
        p.addLine(to: CGPoint(x: c.x + r, y: c.y))
        let gap: F = 48 * F.pi / 180
        addArc(p, c: c, r: r, from: 0, to: -(2 * F.pi - gap))
        return (p, 104)
    }

    /// Space before each letter, tuned by eye for even rhythm (round-round tight, straight-straight open).
    var centerline: CGPath {
        let p = CGMutablePath()
        var x: F = 0
        var steps: [((F) -> (CGPath, F), F)] = [(t, 0), (o, 7), (q, 13), (u, 17), (eGlyph, 15)]
        if !withT { steps.removeFirst(); steps[0].1 = 0 }
        for (i, (glyph, before)) in steps.enumerated() {
            x += before + (i > 0 ? tracking : 0)
            let (gp, adv) = glyph(x)
            p.addPath(gp)
            x += adv
        }
        return p
    }

    var outline: CGPath { stroke(centerline, w) }
    var bounds: CGRect { outline.boundingBoxOfPath }
}

// MARK: - Preview

func preview(_ dir: URL) {
    let c = Canvas(2400, 1400)
    c.fill(c.bounds, Palette.paper)
    let m = PressMark.large
    let t = fit(m.bounds, width: 1000, center: CGPoint(x: 700, y: 360))
    c.fill(transformed(m.bar, t), Palette.ink)
    c.fill(transformed(m.dot, t), Palette.ember)
    let s = PressMark.small
    let t2 = fit(s.bounds, width: 600, center: CGPoint(x: 1800, y: 360))
    c.fill(transformed(s.bar, t2), Palette.ink)
    c.fill(transformed(s.dot, t2), Palette.ember)
    // centreline proof
    c.ctx.addPath(transformed(m.centerline, t))
    c.ctx.setStrokeColor(Palette.ember.cg)
    c.ctx.setLineWidth(1)
    c.ctx.strokePath()

    let wm = Wordmark()
    let wt = fit(wm.bounds, width: 1500, center: CGPoint(x: 1200, y: 1000))
    c.fill(transformed(wm.outline, wt), Palette.ink)
    // guides: baseline and x-height
    let base = CGPoint(x: 0, y: 0).applying(wt).y
    let xh = CGPoint(x: 0, y: -100).applying(wt).y
    c.fill(CGRect(x: 0, y: base, width: 2400, height: 1), Palette.ember.alpha(0.6))
    c.fill(CGRect(x: 0, y: xh, width: 2400, height: 1), Palette.ember.alpha(0.6))
    c.save(dir.appendingPathComponent("preview.png"))
}

// MARK: - App icon (macOS 11+ grid: 1024 canvas, 824 tile, shadow below)

func tileRect(_ px: F) -> CGRect {
    let s = px / 1024
    return CGRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
}

/// Tile with Apple's drop shadow, filled by `paint` inside the squircle.
func drawTile(_ c: Canvas, _ px: F, paint: (CGPath, CGRect) -> Void) {
    let s = px / 1024
    let rect = tileRect(px)
    let tile = squircle(rect)
    c.ctx.saveGState()
    c.shadow(dy: 10 * s, blur: 20 * s, Palette.black.alpha(0.30))
    c.fill(tile, Palette.night)
    c.ctx.restoreGState()
    c.ctx.saveGState()
    c.ctx.addPath(tile)
    c.ctx.clip()
    paint(tile, rect)
    c.ctx.restoreGState()
}

func pressIcon(_ pxInt: Int) -> CGImage {
    let px = F(pxInt)
    let s = px / 1024
    let c = Canvas(pxInt, pxInt)
    let detail = px >= 128
    drawTile(c, px) { tile, rect in
        // Black glass: graphite at the top, night at the bottom, a soft light from above.
        c.fill(tile, linear: gradient([(Palette.graphite, 0), (Palette.night, 1)]),
               from: CGPoint(x: 0, y: rect.minY), to: CGPoint(x: 0, y: rect.maxY))
        c.radial(gradient([(Palette.white.alpha(0.10), 0), (Palette.white.alpha(0), 1)]),
                 center: CGPoint(x: rect.midX, y: rect.minY), radius: rect.width * 0.75)
        if detail {
            // The dots pattern of the themes, barely there.
            let step = 34 * s
            let r = max(0.6, 1.5 * s)
            c.ctx.setFillColor(Palette.white.alpha(0.045).cg)
            var y = rect.minY + step / 2
            while y < rect.maxY {
                var x = rect.minX + step / 2
                while x < rect.maxX {
                    c.ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
                    x += step
                }
                y += step
            }
            // Rim light along the top edge.
            let rim = stroke(squircle(rect.insetBy(dx: 1.5 * s, dy: 1.5 * s)), 3 * s)
            c.fill(rim, linear: gradient([(Palette.white.alpha(0.16), 0), (Palette.white.alpha(0), 0.45)]),
                   from: CGPoint(x: 0, y: rect.minY), to: CGPoint(x: 0, y: rect.maxY))
        }
    }

    var m = PressMark.optical(px)
    let widthShare: F = px <= 16 ? 0.82 : (px <= 32 ? 0.78 : 0.72)
    let rect = tileRect(px)
    let center = CGPoint(x: rect.midX, y: rect.midY + 6 * s)
    var t = fit(m.bounds, width: rect.width * widthShare, center: center)
    if px <= 64 {
        // Small sizes: whole-pixel bar, sitting on the pixel grid.
        let k = t.a
        m.t = max(2, (m.t * k).rounded()) / k
        t = fit(m.bounds, width: rect.width * widthShare, center: center)
        let top = (-m.t / 2) * t.a + t.ty
        t.ty -= top - top.rounded()
    }
    let bar = transformed(m.bar, t)
    let dot = transformed(m.dot, t)
    let dotC = m.dotCenter.applying(t)
    let dotR = m.R * t.a

    c.ctx.saveGState()
    c.ctx.addPath(squircle(rect))
    c.ctx.clip()
    if detail {
        // Light spilled by the touch onto the glass.
        c.radial(gradient([(Palette.ember.alpha(0.34), 0), (Palette.ember.alpha(0.10), 0.45), (Palette.ember.alpha(0), 1)]),
                 center: CGPoint(x: dotC.x, y: dotC.y + dotR * 0.6), radius: dotR * 4.2)
    }
    // The bar: warm white, lifted from the glass.
    c.ctx.saveGState()
    if detail { c.shadow(dy: 8 * s, blur: 18 * s, Palette.black.alpha(0.55)) }
    c.fill(bar, Palette.paper)
    c.ctx.restoreGState()
    if detail {
        let bb = bar.boundingBoxOfPath
        c.fill(bar, linear: gradient([(Palette.white, 0), (Palette.paper, 0.5), (RGB(0xD9D5CE), 1)]),
               from: CGPoint(x: 0, y: bb.minY), to: CGPoint(x: 0, y: bb.maxY))
    }
    if detail {
        // The bar picks up the ember light where it is pressed.
        c.radial(gradient([(Palette.ember.alpha(0.55), 0), (Palette.ember.alpha(0.18), 0.55), (Palette.ember.alpha(0), 1)]),
                 center: dotC, radius: dotR * 2.4, clip: bar)
    }
    // The touch: an ember dot that glows.
    c.ctx.saveGState()
    if detail { c.shadow(dy: 0, blur: 40 * s, Palette.ember.alpha(0.9)) }
    c.fill(dot, Palette.ember)
    c.ctx.restoreGState()
    if detail {
        c.fill(dot, linear: gradient([(Palette.emberLight, 0), (Palette.ember, 0.7)]),
               from: CGPoint(x: 0, y: dotC.y - dotR), to: CGPoint(x: 0, y: dotC.y + dotR))
        c.radial(gradient([(Palette.white.alpha(0.22), 0), (Palette.white.alpha(0), 1)]),
                 center: CGPoint(x: dotC.x, y: dotC.y - dotR * 0.55), radius: dotR * 0.8, clip: dot)
    }
    c.ctx.restoreGState()
    return c.image()
}

// MARK: - Menu bar glyph (template image: black with alpha, 18 pt)

/// Drawn in points, whole-pixel bar at each scale.
struct StatusSpec {
    var width: F = 18, height: F = 18
    var mark = PressMark(t: 1.5, R: 2.45, g: 1.0, lift: 1.3, theta: 32, D: 5.7, L: 8.25, a1: 0.30, a2: 0.55)
}

func statusGlyph(scale: Int, spec: StatusSpec = StatusSpec()) -> CGImage {
    let k = F(scale)
    let w = Int(spec.width) * scale, h = Int(spec.height) * scale
    let c = Canvas(w, h)
    var m = spec.mark
    m.t = max(1, (m.t * k).rounded()) / k
    var t = CGAffineTransform(scaleX: k, y: k)
    let b = m.bounds.applying(t)
    let dx = F(w) / 2 - b.midX
    var dy = F(h) / 2 - b.midY
    // Put the flat bar on whole pixels.
    let top = (-m.t / 2) * k + dy
    dy -= top - top.rounded()
    t = t.concatenating(CGAffineTransform(translationX: dx, y: dy))
    c.fill(transformed(m.bar, t), Palette.black)
    c.fill(transformed(m.dot, t), Palette.black)
    return c.image()
}

// MARK: - Lockup and SVG

struct Shape {
    let path: CGPath
    let color: RGB
}

/// Mark + wordmark, in wordmark units (x-height 100). The bar is as thick as the letters.
func lockup(bar: RGB, dot: RGB, word: RGB) -> [Shape] {
    let wm = Wordmark()
    let m = PressMark.logo
    let k = wm.w / m.t * 1.05
    let gap: F = 58
    let mb = m.bounds
    // The flat bar sits on the middle of the x-height.
    let t = CGAffineTransform(translationX: 0, y: -50).scaledBy(x: k, y: k).translatedBy(x: -mb.minX, y: 0)
    let markWidth = mb.width * k
    let wt = CGAffineTransform(translationX: markWidth + gap - wm.bounds.minX, y: 0)
    return [Shape(path: transformed(m.bar, t), color: bar),
            Shape(path: transformed(m.dot, t), color: dot),
            Shape(path: transformed(wm.outline, wt), color: word)]
}

func markShapes(bar: RGB, dot: RGB) -> [Shape] {
    let m = PressMark.logo
    return [Shape(path: m.bar, color: bar), Shape(path: m.dot, color: dot)]
}

func bounds(_ shapes: [Shape]) -> CGRect {
    shapes.map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
}

func svgNumber(_ v: F) -> String {
    let r = (v * 100).rounded() / 100
    var s = String(format: "%.2f", r)
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s == "-0" ? "0" : s
}

func svgPathData(_ path: CGPath) -> String {
    var d: [String] = []
    path.applyWithBlock { el in
        let e = el.pointee
        let p = e.points
        func pt(_ i: Int) -> String { svgNumber(p[i].x) + " " + svgNumber(p[i].y) }
        switch e.type {
        case .moveToPoint: d.append("M" + pt(0))
        case .addLineToPoint: d.append("L" + pt(0))
        case .addQuadCurveToPoint: d.append("Q" + pt(0) + " " + pt(1))
        case .addCurveToPoint: d.append("C" + pt(0) + " " + pt(1) + " " + pt(2))
        case .closeSubpath: d.append("Z")
        @unknown default: break
        }
    }
    return d.joined()
}

/// Writes shapes as plain filled paths (no fonts, no strokes, no filters) with `pad` around them.
func writeSVG(_ shapes: [Shape], to url: URL, title: String, pad: F, height: F) {
    let b = bounds(shapes).insetBy(dx: -pad, dy: -pad)
    let s = height / b.height
    let t = CGAffineTransform(scaleX: s, y: s).translatedBy(x: -b.minX, y: -b.minY)
    let w = b.width * s
    var out = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \(svgNumber(w)) \(svgNumber(height))\" "
    out += "width=\"\(svgNumber(w))\" height=\"\(svgNumber(height))\" role=\"img\" aria-label=\"\(title)\">\n"
    out += "  <title>\(title)</title>\n"
    for sh in shapes {
        out += "  <path fill=\"\(sh.color.hex)\" d=\"\(svgPathData(transformed(sh.path, t)))\"/>\n"
    }
    out += "</svg>\n"
    try! out.write(to: url, atomically: true, encoding: .utf8)
}

func drawShapes(_ c: Canvas, _ shapes: [Shape], in rect: CGRect) {
    let b = bounds(shapes)
    let s = min(rect.width / b.width, rect.height / b.height)
    let t = CGAffineTransform(translationX: rect.midX, y: rect.midY).scaledBy(x: s, y: s)
        .translatedBy(x: -b.midX, y: -b.midY)
    for sh in shapes { c.fill(transformed(sh.path, t), sh.color) }
}

// MARK: - Template mask helper

extension Canvas {
    /// Draws a template image (black with alpha) in `color`, the way AppKit tints it.
    func mask(_ image: CGImage, in rect: CGRect, _ color: RGB) {
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        let r = CGRect(origin: .zero, size: rect.size)
        ctx.clip(to: r, mask: image)
        ctx.setFillColor(color.cg)
        ctx.fill(r)
        ctx.restoreGState()
    }

    func rounded(_ rect: CGRect, radius: F, _ c: RGB) {
        fill(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil), c)
    }

    func paragraph(_ s: String, in rect: CGRect, size: F, weight: NSFont.Weight = .regular, color: RGB,
                   lineHeight: F = 1.32) {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = lineHeight
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: NSColor(cgColor: color.cg)!,
            .paragraphStyle: style,
        ]
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSAttributedString(string: s, attributes: attrs).draw(with: rect, options: [.usesLineFragmentOrigin])
        NSGraphicsContext.restoreGraphicsState()
    }
}

/// A black glyph of `paths` fitted to `widthPt` inside an 18 pt square, for the contact sheet.
func templateGlyph(_ paths: [CGPath], widthPt: F, scale: Int) -> CGImage {
    let k = F(scale)
    let side = 18 * scale
    let c = Canvas(side, side)
    let b = paths.map { $0.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
    let t = fit(b, width: widthPt * k, center: CGPoint(x: F(side) / 2, y: F(side) / 2))
    for p in paths { c.fill(transformed(p, t), Palette.black) }
    return c.image()
}

/// Any mark next to the wordmark: the mark is `height` tall, centred on the x-height.
func lockup(mark: [Shape], height: F, gap: F, weight: F, word: RGB) -> [Shape] {
    var wm = Wordmark()
    wm.w = weight
    let b = bounds(mark)
    let k = height / b.height
    let t = CGAffineTransform(translationX: 0, y: -50).scaledBy(x: k, y: k).translatedBy(x: -b.minX, y: -b.midY)
    let wt = CGAffineTransform(translationX: b.width * k + gap - wm.bounds.minX, y: 0)
    return mark.map { Shape(path: transformed($0.path, t), color: $0.color) } + [Shape(path: transformed(wm.outline, wt), color: word)]
}

/// Concept 2: the mark stands in for the T, cap height 128, then "oque".
func letterLockup(mark: [Shape], weight: F, word: RGB) -> [Shape] {
    var wm = Wordmark()
    wm.w = weight
    wm.withT = false
    let b = bounds(mark)
    let k = 128 / b.height
    let t = CGAffineTransform(translationX: 0, y: -128).scaledBy(x: k, y: k).translatedBy(x: -b.minX, y: -b.minY)
    let wt = CGAffineTransform(translationX: b.width * k + 4 - wm.bounds.minX, y: 0)
    return mark.map { Shape(path: transformed($0.path, t), color: $0.color) } + [Shape(path: transformed(wm.outline, wt), color: word)]
}

// MARK: - Concept 2, "Reach" (on the sheet only)
// Seen from above, a finger rises from the keys and reaches the bar: a T for Toque.

struct ReachMark {
    var t: F = 150, L: F = 360, gap: F = 62, stemT: F = 136, stem: F = 470

    var bar: CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -L, y: 0))
        p.addLine(to: CGPoint(x: L, y: 0))
        return stroke(p, t)
    }

    var fingerTop: F { t / 2 + gap + stemT / 2 }

    func finger(length: F? = nil) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: fingerTop))
        p.addLine(to: CGPoint(x: 0, y: fingerTop + (length ?? stem)))
        return stroke(p, stemT)
    }

    var bounds: CGRect { bar.boundingBoxOfPath.union(finger().boundingBoxOfPath) }
}

func reachIcon(_ pxInt: Int) -> CGImage {
    let px = F(pxInt)
    let s = px / 1024
    let c = Canvas(pxInt, pxInt)
    let rect = tileRect(px)
    drawTile(c, px) { tile, r in
        c.fill(tile, linear: gradient([(RGB(0xFF8D4A), 0), (RGB(0xEC4A16), 1)]),
               from: CGPoint(x: 0, y: r.minY), to: CGPoint(x: 0, y: r.maxY))
        c.radial(gradient([(Palette.white.alpha(0.20), 0), (Palette.white.alpha(0), 1)]),
                 center: CGPoint(x: r.midX, y: r.minY), radius: r.width * 0.8)
    }
    var m = ReachMark()
    if px <= 32 { m.t = 200; m.stemT = 180; m.gap = 90 }
    let t = fit(m.bounds, width: rect.width * (px <= 32 ? 0.76 : 0.64), center: CGPoint(x: rect.midX, y: rect.midY - 30 * s))
    let fingerTopPx = CGPoint(x: 0, y: m.fingerTop).applying(t).y
    let length = (rect.maxY + 20 * s - fingerTopPx) / t.a
    let finger = transformed(m.finger(length: length), t)
    let bar = transformed(m.bar, t)
    c.ctx.saveGState()
    c.ctx.addPath(squircle(rect))
    c.ctx.clip()
    let fb = finger.boundingBoxOfPath
    c.fill(finger, linear: gradient([(Palette.white.alpha(0.95), 0), (Palette.white.alpha(0.30), 1)]),
           from: CGPoint(x: 0, y: fb.minY), to: CGPoint(x: 0, y: rect.maxY))
    c.ctx.saveGState()
    if px >= 128 { c.shadow(dy: 10 * s, blur: 24 * s, RGB(0x8A2200).alpha(0.45)) }
    c.fill(bar, Palette.white)
    c.ctx.restoreGState()
    c.ctx.restoreGState()
    return c.image()
}

// MARK: - Concept 3, "Tap and slide" (on the sheet only)
// The two gestures of the bar, a tap and a slide, as a dot and a dash.

struct TapSlideMark {
    var r: F = 100, gap: F = 66, len: F = 360
    var dot: CGPath { circle(.zero, r) }
    var slide: CGPath {
        let x0 = 2 * r + gap
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x0, y: 0))
        p.addLine(to: CGPoint(x: x0 + len, y: 0))
        return stroke(p, 2 * r)
    }
    var bounds: CGRect { dot.boundingBoxOfPath.union(slide.boundingBoxOfPath) }
}

func tapSlideIcon(_ pxInt: Int) -> CGImage {
    let px = F(pxInt)
    let s = px / 1024
    let c = Canvas(pxInt, pxInt)
    let rect = tileRect(px)
    drawTile(c, px) { tile, r in
        c.fill(tile, linear: gradient([(RGB(0xFCFBF8), 0), (RGB(0xE6E2D9), 1)]),
               from: CGPoint(x: 0, y: r.minY), to: CGPoint(x: 0, y: r.maxY))
    }
    let m = TapSlideMark()
    let t = fit(m.bounds, width: rect.width * (px <= 32 ? 0.80 : 0.66), center: CGPoint(x: rect.midX, y: rect.midY))
    c.ctx.saveGState()
    if px >= 128 { c.shadow(dy: 8 * s, blur: 18 * s, Palette.black.alpha(0.22)) }
    c.fill(transformed(m.slide, t), Palette.ink)
    c.fill(transformed(m.dot, t), Palette.ember)
    c.ctx.restoreGState()
    return c.image()
}

// MARK: - Social preview (1280 x 640)

func socialPreview() -> CGImage {
    let W: F = 1280, H: F = 640
    let c = Canvas(Int(W), Int(H))
    c.fill(c.bounds, Palette.night)
    c.fill(CGPath(rect: c.bounds, transform: nil), linear: gradient([(RGB(0x17181D), 0), (RGB(0x0B0C0F), 1)]),
           from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: H))
    // The dots pattern of the themes.
    c.ctx.setFillColor(Palette.white.alpha(0.05).cg)
    var y: F = 16
    while y < H {
        var x: F = 16
        while x < W {
            c.ctx.fillEllipse(in: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4))
            x += 32
        }
        y += 32
    }
    // Lockup and line.
    drawShapes(c, lockup(bar: Palette.paper, dot: Palette.ember, word: Palette.paper),
               in: CGRect(x: 340, y: 132, width: 600, height: 128))
    c.text("A Touch Bar you can design.", at: CGPoint(x: W / 2, y: 292), size: 46, weight: .medium,
           color: Palette.paper.alpha(0.80), tracking: -0.6, align: .center)

    // A Touch Bar, drawn with the brand: keys, a pressed key lit in ember, and the elastic slider.
    let strip = CGRect(x: 110, y: 440, width: 1060, height: 76)
    c.radial(gradient([(Palette.ember.alpha(0.20), 0), (Palette.ember.alpha(0), 1)]),
             center: CGPoint(x: 760, y: strip.midY), radius: 420)
    c.ctx.saveGState()
    c.shadow(dy: 18, blur: 40, Palette.black.alpha(0.6))
    c.rounded(strip, radius: 14, Palette.black)
    c.ctx.restoreGState()
    c.fill(stroke(CGPath(roundedRect: strip.insetBy(dx: 0.5, dy: 0.5), cornerWidth: 14, cornerHeight: 14, transform: nil), 1),
           Palette.white.alpha(0.10))

    let keyH: F = 56
    let ky = strip.midY - keyH / 2
    func key(_ x: F, _ w: F, _ label: String, lit: Bool = false) {
        let r = CGRect(x: x, y: ky, width: w, height: keyH)
        if lit {
            c.ctx.saveGState()
            c.shadow(dy: 0, blur: 22, Palette.ember.alpha(0.7))
            c.rounded(r, radius: 11, Palette.ember)
            c.ctx.restoreGState()
            c.fill(CGPath(roundedRect: r, cornerWidth: 11, cornerHeight: 11, transform: nil),
                   linear: gradient([(Palette.emberLight, 0), (Palette.ember, 1)]),
                   from: CGPoint(x: 0, y: r.minY), to: CGPoint(x: 0, y: r.maxY))
        } else {
            c.rounded(r, radius: 11, RGB(0x202127))
        }
        c.text(label, at: CGPoint(x: r.midX, y: r.midY - 15), size: 24, weight: .medium,
               color: lit ? Palette.white : Palette.paper.alpha(0.92), align: .center)
    }
    var x = strip.minX + 10
    key(x, 92, "esc"); x += 92 + 10
    key(x, 196, "Focus 24:59"); x += 196 + 10
    key(x, 180, "Ask Claude", lit: true); x += 180 + 10
    // The elastic slider: the mark itself, the bar giving way under the knob.
    var m = PressMark.large
    let sliderRect = CGRect(x: x + 18, y: ky + 4, width: 360, height: keyH - 8)
    let sk = sliderRect.height / m.bounds.height
    m.L = (sliderRect.width / 2) / sk - m.t / 2
    let st = CGAffineTransform(translationX: sliderRect.midX, y: sliderRect.midY).scaledBy(x: sk, y: sk)
        .translatedBy(x: -m.bounds.midX, y: -m.bounds.midY)
    c.fill(transformed(m.bar, st), Palette.paper.alpha(0.55))
    c.ctx.saveGState()
    c.shadow(dy: 0, blur: 16, Palette.ember.alpha(0.8))
    c.fill(transformed(m.dot, st), Palette.ember)
    c.ctx.restoreGState()
    x = sliderRect.maxX + 18
    key(x, strip.maxX - 10 - x, "9:41")
    return c.image()
}

// MARK: - Contact sheet

struct Concept {
    let title: String
    let idea: String
    let icon: (Int) -> CGImage
    let light: [Shape]
    let dark: [Shape]
    let glyph: CGImage
    let colors: [(String, RGB)]
    let chosen: Bool
}

func concepts() -> [Concept] {
    let reach = ReachMark()
    let tap = TapSlideMark()
    let st = StatusSpec()
    return [
        Concept(title: "1  Pressão",
                idea: "A barra cede sob o dedo e volta, como a Elástica. O ponto é o toque, na cor do destaque que acende sob o dedo.",
                icon: pressIcon,
                light: lockup(bar: Palette.ink, dot: Palette.ember, word: Palette.ink),
                dark: lockup(bar: Palette.paper, dot: Palette.ember, word: Palette.paper),
                glyph: statusGlyph(scale: 2, spec: st),
                colors: [("ink", Palette.ink), ("paper", Palette.paper), ("ember", Palette.ember), ("graphite", Palette.graphite)],
                chosen: true),
        Concept(title: "2  Alcance",
                idea: "Visto de cima, o dedo sobe do teclado e alcança a barra. Um T de Toque, laranja e direto.",
                icon: reachIcon,
                light: letterLockup(mark: [Shape(path: reach.bar, color: Palette.ink), Shape(path: reach.finger(), color: Palette.ember)],
                                    weight: 21, word: Palette.ink),
                dark: letterLockup(mark: [Shape(path: reach.bar, color: Palette.paper), Shape(path: reach.finger(), color: Palette.ember)],
                                   weight: 21, word: Palette.paper),
                glyph: templateGlyph([ReachMark(t: 190, L: 360, gap: 90, stemT: 170, stem: 420).bar,
                                      ReachMark(t: 190, L: 360, gap: 90, stemT: 170, stem: 420).finger()], widthPt: 13, scale: 2),
                colors: [("ember", RGB(0xFF8D4A)), ("fire", RGB(0xEC4A16)), ("ink", Palette.ink), ("white", Palette.white)],
                chosen: false),
        Concept(title: "3  Toque e deslize",
                idea: "Os dois gestos da barra, tocar e deslizar, num ponto e num traço. Mínimo, quase tipográfico.",
                icon: tapSlideIcon,
                light: lockup(mark: [Shape(path: tap.dot, color: Palette.ember), Shape(path: tap.slide, color: Palette.ink)],
                              height: 54, gap: 52, weight: 12, word: Palette.ink),
                dark: lockup(mark: [Shape(path: tap.dot, color: Palette.ember), Shape(path: tap.slide, color: Palette.paper)],
                             height: 54, gap: 52, weight: 12, word: Palette.paper),
                glyph: templateGlyph([TapSlideMark(r: 100, gap: 80, len: 300).dot, TapSlideMark(r: 100, gap: 80, len: 300).slide],
                                     widthPt: 16, scale: 2),
                colors: [("paper", RGB(0xFCFBF8)), ("ink", Palette.ink), ("ember", Palette.ember), ("stone", RGB(0xE6E2D9))],
                chosen: false),
    ]
}

func sheet(_ out: URL) {
    let W: F = 2400, H: F = 1400
    let c = Canvas(Int(W), Int(H))
    c.fill(c.bounds, RGB(0xEEECE7))
    c.text("Toque · identidade", at: CGPoint(x: 80, y: 56), size: 40, weight: .semibold, color: Palette.ink, tracking: -0.4)
    c.text("Três conceitos de marca. O 1 está implementado: ícone do app, ícone da barra de menus e Resources/Brand. Os outros ficam aqui para trocar depois.",
           at: CGPoint(x: 80, y: 114), size: 22, color: Palette.mist)
    c.text("19/12/2026", at: CGPoint(x: W - 80, y: 66), size: 22, color: Palette.mist, align: .right)

    for (i, k) in concepts().enumerated() {
        let x0 = 80 + F(i) * 760
        let card = CGRect(x: x0, y: 180, width: 720, height: 1160)
        c.ctx.saveGState()
        c.shadow(dy: 2, blur: 10, Palette.black.alpha(0.06))
        c.rounded(card, radius: 28, Palette.white)
        c.ctx.restoreGState()
        if k.chosen {
            c.fill(stroke(CGPath(roundedRect: card.insetBy(dx: 1.5, dy: 1.5), cornerWidth: 27, cornerHeight: 27, transform: nil), 3),
                   Palette.ember)
        }
        c.text(k.title, at: CGPoint(x: x0 + 40, y: 214), size: 30, weight: .semibold, color: Palette.ink, tracking: -0.2)
        if k.chosen {
            let tag = CGRect(x: x0 + 720 - 40 - 150, y: 218, width: 150, height: 34)
            c.rounded(tag, radius: 17, Palette.ember)
            c.text("ESCOLHIDO", at: CGPoint(x: tag.midX + 0.75, y: tag.minY + 7), size: 15, weight: .bold,
                   color: Palette.white, tracking: 1.5, align: .center)
        }
        // Icon, large and at real sizes.
        let big = k.icon(1024)
        c.draw(big, in: CGRect(x: x0 + 20, y: 270, width: 350, height: 350))
        let rx = x0 + 400
        c.text("Tamanho real", at: CGPoint(x: rx, y: 290), size: 16, weight: .medium, color: Palette.mist)
        var sx = rx
        for px in [64, 32, 16] {
            c.draw(k.icon(px), in: CGRect(x: sx, y: 360 - F(px) / 2, width: F(px), height: F(px)), smooth: false)
            sx += F(px) + 22
        }
        c.text("16 e 32 px ampliados", at: CGPoint(x: rx, y: 420), size: 16, weight: .medium, color: Palette.mist)
        c.draw(k.icon(16), in: CGRect(x: rx, y: 452, width: 128, height: 128), smooth: false)
        c.draw(k.icon(32), in: CGRect(x: rx + 148, y: 452, width: 128, height: 128), smooth: false)

        // Lockups.
        let lightBox = CGRect(x: x0 + 40, y: 640, width: 640, height: 150)
        c.rounded(lightBox, radius: 18, Palette.paper)
        drawShapes(c, k.light, in: lightBox.insetBy(dx: 70, dy: 40))
        let darkBox = CGRect(x: x0 + 40, y: 806, width: 640, height: 150)
        c.rounded(darkBox, radius: 18, Palette.night)
        drawShapes(c, k.dark, in: darkBox.insetBy(dx: 70, dy: 40))

        // Menu bar, light and dark, glyph at its real 2x size.
        for (j, (bg, fg, txt)) in [(RGB(0xE4E3E0), Palette.black.alpha(0.85), Palette.black.alpha(0.85)),
                                    (RGB(0x1E1F22), Palette.white.alpha(0.92), Palette.white.alpha(0.92))].enumerated() {
            let bar = CGRect(x: x0 + 40 + F(j) * 328, y: 974, width: 312, height: 52)
            c.rounded(bar, radius: 12, bg)
            c.mask(k.glyph, in: CGRect(x: bar.minX + 26, y: bar.midY - 18, width: 36, height: 36), fg)
            c.text("Sex 9:41", at: CGPoint(x: bar.maxX - 22, y: bar.midY - 13), size: 21, weight: .medium, color: txt, align: .right)
        }

        c.paragraph(k.idea, in: CGRect(x: x0 + 40, y: 1052, width: 640, height: 120), size: 23, color: Palette.ink)

        // Colours.
        for (j, (name, col)) in k.colors.enumerated() {
            let sw = CGRect(x: x0 + 40 + F(j) * 160, y: 1200, width: 44, height: 44)
            c.rounded(sw, radius: 12, col)
            c.fill(stroke(CGPath(roundedRect: sw.insetBy(dx: 0.5, dy: 0.5), cornerWidth: 12, cornerHeight: 12, transform: nil), 1),
                   Palette.black.alpha(0.10))
            c.text(name, at: CGPoint(x: sw.maxX + 12, y: 1200), size: 16, weight: .medium, color: Palette.ink)
            c.text(col.hex, at: CGPoint(x: sw.maxX + 12, y: 1222), size: 15, color: Palette.mist, mono: true)
        }
    }
    c.save(out)
}

// MARK: - Writing the assets

func writeAll() {
    let fm = FileManager.default

    // App icon: one file per pixel size, reused across 1x/2x slots like Xcode does.
    let iconDir = assetsDir.appendingPathComponent("AppIcon.appiconset")
    for name in (try? fm.contentsOfDirectory(atPath: iconDir.path)) ?? [] where name.hasPrefix("logo-") {
        try? fm.removeItem(at: iconDir.appendingPathComponent(name))
    }
    for px in [16, 32, 64, 128, 256, 512, 1024] {
        savePNG(pressIcon(px), iconDir.appendingPathComponent("icon-\(px).png"))
    }
    let slots: [(Int, Int, Int)] = [(16, 1, 16), (16, 2, 32), (32, 1, 32), (32, 2, 64), (128, 1, 128),
                                    (128, 2, 256), (256, 1, 256), (256, 2, 512), (512, 1, 512), (512, 2, 1024)]
    let images = slots.map { size, scale, file in
        "    {\n      \"size\" : \"\(size)x\(size)\",\n      \"idiom\" : \"mac\",\n      \"filename\" : \"icon-\(file).png\",\n      \"scale\" : \"\(scale)x\"\n    }"
    }
    let iconJSON = "{\n  \"images\" : [\n" + images.joined(separator: ",\n") +
        "\n  ],\n  \"info\" : {\n    \"version\" : 1,\n    \"author\" : \"xcode\"\n  }\n}\n"
    try! iconJSON.write(to: iconDir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

    // Menu bar and Control Strip glyph: template image, 18 pt at 1x and 2x.
    let statusDir = assetsDir.appendingPathComponent("StatusImage.imageset")
    savePNG(statusGlyph(scale: 1), statusDir.appendingPathComponent("StatusImage.png"))
    savePNG(statusGlyph(scale: 2), statusDir.appendingPathComponent("StatusImage@2x.png"))
    let statusJSON = """
    {
      "images" : [
        {
          "idiom" : "universal",
          "filename" : "StatusImage.png",
          "scale" : "1x"
        },
        {
          "idiom" : "universal",
          "filename" : "StatusImage@2x.png",
          "scale" : "2x"
        },
        {
          "idiom" : "universal",
          "scale" : "3x"
        }
      ],
      "info" : {
        "version" : 1,
        "author" : "xcode"
      },
      "properties" : {
        "template-rendering-intent" : "template"
      }
    }

    """
    try! statusJSON.write(to: statusDir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

    // Brand files.
    writeSVG(lockup(bar: Palette.ink, dot: Palette.ember, word: Palette.ink),
             to: brandDir.appendingPathComponent("logo.svg"), title: "Toque", pad: 2, height: 128)
    writeSVG(lockup(bar: Palette.paper, dot: Palette.ember, word: Palette.paper),
             to: brandDir.appendingPathComponent("logo-dark.svg"), title: "Toque", pad: 2, height: 128)
    writeSVG(markShapes(bar: Palette.ink, dot: Palette.ember),
             to: brandDir.appendingPathComponent("mark.svg"), title: "Toque", pad: 4, height: 128)
    savePNG(socialPreview(), brandDir.appendingPathComponent("social-preview.png"))
    savePNG(pressIcon(1024), brandDir.appendingPathComponent("app-icon.png"))
    print("wrote app icon, status image and brand files")
}

// MARK: - Main

let args = Array(CommandLine.arguments.dropFirst())
switch args.first {
case nil:
    writeAll()
case "sheet" where args.count == 2:
    sheet(URL(fileURLWithPath: args[1]))
case "social" where args.count == 2:
    savePNG(socialPreview(), URL(fileURLWithPath: args[1]))
case "preview" where args.count == 2:
    preview(URL(fileURLWithPath: args[1]))
default:
    print("usage: swift brand.swift [sheet <out.png> | social <out.png> | preview <dir>]")
    exit(1)
}
