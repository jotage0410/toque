// RGB effects: light that moves across the bar, its buttons, their outlines or their text.
//
// Everything is Core Animation: gradient, shape and plain layers with repeating animations that run in the
// render server, so the app itself does no work per frame and there is no timer. Every repeating animation
// starts at one shared moment (`EffectRegistry.epoch`) and is offset by where its button sits on the bar, so
// neighbouring buttons show one continuous effect and a button that is rebuilt (a clock that grows by a
// digit) picks the animation up where it was.
//
// The effects stop, leaving a still frame, with Reduce Motion, in Low Power Mode, and while the bar is not in
// a window or its window is hidden. Ripple and Reactive answer touches; in a still frame they only fade.

import AppKit

/// `"effect"` in a theme or on an item.
struct BarEffect: Equatable {
    enum Kind: String, CaseIterable {
        case spectrum, breathing, wave, aurora, chase, starlight, ripple, reactive, none

        init?(name: String) {
            guard let kind = Self.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(name) == .orderedSame }) else { return nil }
            self = kind
        }
    }

    enum Target: String, CaseIterable {
        case background, buttons, borders, text

        init?(name: String) {
            guard let target = Self.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(name) == .orderedSame }) else { return nil }
            self = target
        }
    }

    var kind: Kind
    var colors: [NSColor]
    var speed: CGFloat
    var intensity: CGFloat
    var target: Target

    static let defaultColors: [NSColor] = ["#FF2D55", "#FF9500", "#FFD60A", "#34C759", "#00C7FF", "#5856D6", "#AF52DE"].compactMap(\.strictHexColor)
    static let speedRange: ClosedRange<CGFloat> = 0.25 ... 4
    static let defaultIntensity: CGFloat = 0.7
    static let off = BarEffect(kind: .none)

    /// Out-of-range values are brought back into range; no colours (or none valid) give the rainbow.
    init(kind: Kind, colors: [NSColor]? = nil, speed: CGFloat? = nil, intensity: CGFloat? = nil, target: Target? = nil) {
        self.kind = kind
        self.colors = (colors?.isEmpty == false ? colors : nil) ?? Self.defaultColors
        let s = speed.flatMap { $0.isFinite ? $0 : nil } ?? 1
        self.speed = min(Self.speedRange.upperBound, max(Self.speedRange.lowerBound, s))
        let i = intensity.flatMap { $0.isFinite ? $0 : nil } ?? Self.defaultIntensity
        self.intensity = min(1, max(0, i))
        self.target = target ?? .background
    }

    /// From a theme file: `"none"`, a type name, or the object. Nil when the value is neither.
    init?(json: Any?) {
        if let name = json as? String {
            self.init(kind: Kind(name: name) ?? .none)
            return
        }
        guard let dict = json as? [String: Any] else { return nil }
        func number(_ key: String) -> CGFloat? { (dict[key] as? NSNumber).map { CGFloat(truncating: $0) } }
        let colors = (dict["colors"] as? [Any])?.compactMap { ($0 as? String)?.strictHexColor }
        self.init(kind: (dict["type"] as? String).flatMap(Kind.init(name:)) ?? .none, colors: colors, speed: number("speed"),
                  intensity: number("intensity"), target: (dict["target"] as? String).flatMap(Target.init(name:)))
    }

    /// Draws something: a type other than none, with some intensity.
    var isActive: Bool { kind != .none && intensity > 0 }

    /// The effect a button draws on itself: its own (`"none"` turns the theme's off; "background" on an item
    /// means its own fill), else the theme's unless the theme's lights the bar behind.
    static func forButton(item: BarEffect?, theme: BarEffect?) -> BarEffect? {
        if var own = item {
            guard own.isActive else { return nil }
            if own.target == .background { own.target = .buttons }
            return own
        }
        guard let theme = theme, theme.isActive, theme.target != .background else { return nil }
        return theme
    }
}

extension BarEffect: Decodable {
    private enum Keys: String, CodingKey { case type, colors, speed, intensity, target }

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(), let name = try? single.decode(String.self) {
            self.init(kind: Kind(name: name) ?? .none)
            return
        }
        let c = try decoder.container(keyedBy: Keys.self)
        let colors = (try? c.decode([String].self, forKey: .colors))?.compactMap(\.strictHexColor)
        self.init(kind: (try? c.decode(String.self, forKey: .type)).flatMap(Kind.init(name:)) ?? .none,
                  colors: colors,
                  speed: try? c.decode(CGFloat.self, forKey: .speed),
                  intensity: try? c.decode(CGFloat.self, forKey: .intensity),
                  target: (try? c.decode(String.self, forKey: .target)).flatMap(Target.init(name:)))
    }
}

extension String {
    /// `#RGB`, `#RRGGBB` or `#RRGGBBAA` only; anything else is nil (`hexColor` reads a bad value as black).
    var strictHexColor: NSColor? {
        let hex = hasPrefix("#") ? String(dropFirst()) : self
        guard [3, 6, 8].contains(hex.count), hex.allSatisfy(\.isHexDigit) else { return nil }
        return ("#" + hex).hexColor
    }
}

// MARK: - When effects move

protocol EffectHosting: AnyObject {
    func rebuildEffect()
}

enum EffectRegistry {
    /// The shared start of every repeating animation.
    static let epoch: CFTimeInterval = CACurrentMediaTime()
    /// `-ToqueStillEffects YES`: the still frame, as with Reduce Motion, to look at it without changing the setting.
    static let forcedStill = UserDefaults.standard.bool(forKey: "ToqueStillEffects")

    private static let hosts = NSHashTable<AnyObject>.weakObjects()
    private static var observers: [NSObjectProtocol] = []
    private static var colorIndex = 0

    /// Reduce Motion or Low Power Mode: effects hold a still frame.
    static var isStill: Bool {
        forcedStill || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    static func register(_ host: EffectHosting) {
        hosts.add(host)
        guard observers.isEmpty else { return }
        let refresh: (Notification) -> Void = { _ in DispatchQueue.main.async { refreshAll() } }
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main, using: refresh))
        observers.append(NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: nil, using: refresh))
    }

    static func refreshAll() {
        for case let host as EffectHosting in hosts.allObjects { host.rebuildEffect() }
    }

    /// Ripple and Reactive take the colours in turn, one per touch.
    static func nextColor(of effect: BarEffect) -> NSColor {
        defer { colorIndex += 1 }
        return effect.colors[colorIndex % max(1, effect.colors.count)]
    }

    /// A touch on a button: Ripple and Reactive answer, on the bar behind and on the buttons that have them.
    static func touched(_ view: NSView, at point: NSPoint) {
        guard let root = BarRoot.of(view) else { return }
        let center = view.convert(point, to: root)
        let itemRect = view.convert(view.bounds, to: root)
        for case let backdrop as BarBackdropView in root.subviews {
            backdrop.touched(at: backdrop.convert(center, from: root), item: backdrop.convert(itemRect, from: root))
        }
        for overlay in BarRoot.overlays(in: root) {
            let effect = overlay.effect
            switch effect.kind {
            case .reactive:
                if overlay.superview === view { overlay.flash(color: nextColor(of: effect), delay: 0) }
            case .ripple:
                if isStill {
                    if overlay.superview === view { overlay.flash(color: nextColor(of: effect), delay: 0) }
                } else {
                    let frame = overlay.convert(overlay.bounds, to: root)
                    let distance = abs(frame.midX - center.x)
                    overlay.flash(color: rippleColor(effect), delay: CFTimeInterval(distance / (520 * effect.speed)))
                }
            default:
                break
            }
        }
        rippleTouch = nil
    }

    // One colour per touch for the whole ripple, even across buttons.
    private static var rippleTouch: NSColor?
    private static func rippleColor(_ effect: BarEffect) -> NSColor {
        if let color = rippleTouch { return color }
        let color = nextColor(of: effect)
        rippleTouch = color
        return color
    }

}

/// The view a bar's items live in (the main bar or an open group), marked by `Theme.applyBarBackground`.
enum BarRoot {
    static let identifier = NSUserInterfaceItemIdentifier("io.github.jotage0410.toque.barRoot")

    static func of(_ view: NSView) -> NSView? {
        var current: NSView? = view
        while let candidate = current {
            if candidate.identifier == identifier { return candidate }
            current = candidate.superview
        }
        return nil
    }

    static func overlays(in root: NSView) -> [ButtonEffectOverlay] {
        var result: [ButtonEffectOverlay] = []
        func visit(_ view: NSView) {
            for child in view.subviews {
                if let overlay = child as? ButtonEffectOverlay { result.append(overlay) } else { visit(child) }
            }
        }
        visit(root)
        return result
    }
}

// MARK: - Shapes

/// Where an effect shows inside its host view.
enum EffectShape {
    /// The whole host.
    case rect
    /// A button body.
    case body(CGRect, radius: CGFloat)
    /// A button outline.
    case ring(CGRect, radius: CGFloat, width: CGFloat)
    /// Text and icons (the button's glyphs, rendered to an image).
    case glyph
}

// MARK: - The layers of one effect

/// The layers of one effect in one host: `root` goes into the host's layer, already masked to its shape.
final class EffectLayerSet {
    let root = CALayer()
    let effect: BarEffect
    private var flashLayer: CALayer?
    private var glyphMasks: [CALayer] = []
    private let size: CGSize
    private let still: Bool

    /// `x0`: where the host starts on the bar, so effects line up across buttons. `isBar`: the bar itself
    /// (bigger shapes, faster travel), not one button.
    init(effect: BarEffect, size: CGSize, x0: CGFloat, still: Bool, shape: EffectShape, isBar: Bool, glyph: CGImage?) {
        self.effect = effect
        self.size = size
        self.still = still
        root.opacity = Float(effect.intensity)
        root.masksToBounds = true
        let full = CGRect(origin: .zero, size: size)
        // Everything is laid out in the host's coordinates on a canvas; a body clips it with rounded corners
        // (cheaper than a mask), an outline or glyphs mask it.
        let canvas = CALayer()
        if case let .body(rect, radius) = shape {
            root.frame = rect
            root.cornerRadius = radius
            canvas.frame = CGRect(x: -rect.minX, y: -rect.minY, width: size.width, height: size.height)
        } else {
            root.frame = full
            canvas.frame = full
        }
        root.addSublayer(canvas)

        switch (effect.kind, shape) {
        case (.chase, .ring(let rect, let radius, let width)):
            addChaseRing(to: canvas, rect: rect, radius: radius, width: width, x0: x0, isBar: isBar)
        case (.chase, .rect) where isBar:
            addChaseRing(to: canvas, rect: full.insetBy(dx: 0.75, dy: 0.75), radius: 6, width: 1.5, x0: x0, isBar: true)
        default:
            let content = Self.content(effect, size: size, x0: x0, still: still, isBar: isBar)
            if effect.kind == .ripple || effect.kind == .reactive { flashLayer = content }
            canvas.addSublayer(content)
            root.mask = mask(for: shape, glyph: glyph)
        }
    }

    /// A new image of the button's text and icons, for glyph-shaped effects.
    func updateGlyph(_ image: CGImage?) {
        for layer in glyphMasks { layer.contents = image }
    }

    /// Ripple and Reactive: lights up in `color` and fades.
    func flash(color: NSColor, delay: CFTimeInterval) {
        guard let layer = flashLayer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.backgroundColor = color.cgColor
        CATransaction.commit()
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        let reactive = effect.kind == .reactive || still
        fade.values = [0, 1, 1, 0]
        fade.keyTimes = reactive ? [0, 0.04, 0.12, 1] : [0, 0.18, 0.3, 1]
        fade.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .linear), CAMediaTimingFunction(controlPoints: 0.2, 0, 0.2, 1)]
        fade.duration = CFTimeInterval((reactive ? 1.1 : 0.6) / effect.speed)
        fade.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + delay
        fade.fillMode = .backwards
        layer.add(fade, forKey: "toque.flash")
    }

    // MARK: Masks

    private func mask(for shape: EffectShape, glyph: CGImage?) -> CALayer? {
        switch shape {
        case .rect:
            return nil
        case .body:
            return nil // clipped by the root's rounded corners
        case let .ring(rect, radius, width):
            return Self.ringMask(rect: rect, radius: radius, width: width, frame: root.bounds)
        case .glyph:
            let mask = CALayer()
            mask.frame = root.bounds
            mask.contents = glyph
            mask.contentsGravity = .resize
            glyphMasks.append(mask)
            return mask
        }
    }

    private static func ringMask(rect: CGRect, radius: CGFloat, width: CGFloat, frame: CGRect) -> CAShapeLayer {
        let mask = CAShapeLayer()
        mask.frame = frame
        let ring = rect.insetBy(dx: width / 2, dy: width / 2)
        let r = max(0, radius - width / 2)
        mask.path = CGPath(roundedRect: ring, cornerWidth: r, cornerHeight: r, transform: nil)
        mask.fillColor = nil
        mask.strokeColor = NSColor.black.cgColor
        mask.lineWidth = width
        return mask
    }

    // MARK: Chase on an outline

    /// A beam that runs round the outline like a lit LED strip, over a faint track, with a soft glow. The beam
    /// is a dash of the outline whose phase moves; its colour comes from a slow spectrum underneath.
    private func addChaseRing(to canvas: CALayer, rect: CGRect, radius: CGFloat, width: CGFloat, x0: CGFloat, isBar: Bool) {
        let bounds = canvas.bounds
        let ring = rect.insetBy(dx: width / 2, dy: width / 2)
        let r = max(0, min(radius - width / 2, ring.height / 2))
        let perimeter = 2 * (ring.width + ring.height) - (8 - 2 * .pi) * r
        guard perimeter > 4 else { return }
        let beam = min(isBar ? 260 : 64, max(14, perimeter * (isBar ? 0.14 : 0.3)))
        let travel: CGFloat = (isBar ? 360 : 120) * effect.speed // points per second
        let duration = CFTimeInterval(perimeter / travel)
        let colorEffect = BarEffect(kind: .spectrum, colors: effect.colors, speed: effect.speed * 0.6, intensity: 1, target: effect.target)

        // Bands are wider than the host and shifted; a mask lives in its layer's own coordinates, so each
        // band sits in a host-sized holder that carries the mask.
        func holder(_ content: CALayer) -> CALayer {
            let layer = CALayer()
            layer.frame = bounds
            layer.addSublayer(content)
            return layer
        }
        // The track: the whole outline, faint.
        let track = holder(Self.content(colorEffect, size: size, x0: x0, still: true, isBar: isBar))
        track.opacity = 0.2
        track.mask = Self.ringMask(rect: rect, radius: radius, width: width, frame: bounds)
        canvas.addSublayer(track)

        guard !still else {
            // Still: the whole strip lit, softly.
            track.opacity = 0.75
            return
        }
        for (lineWidth, opacity) in [(width + 3, Float(0.32)), (width, Float(1))] {
            let light = holder(Self.content(colorEffect, size: size, x0: x0, still: false, isBar: isBar))
            light.opacity = opacity
            let dash = CAShapeLayer()
            dash.frame = bounds
            dash.path = CGPath(roundedRect: ring, cornerWidth: r, cornerHeight: r, transform: nil)
            dash.fillColor = nil
            dash.strokeColor = NSColor.black.cgColor
            dash.lineWidth = lineWidth
            dash.lineCap = .round
            dash.lineDashPattern = [NSNumber(value: Double(beam)), NSNumber(value: Double(perimeter - beam))]
            let run = CABasicAnimation(keyPath: "lineDashPhase")
            run.fromValue = 0
            run.toValue = -perimeter
            Self.loop(run, duration: duration, offset: CFTimeInterval(x0 / travel))
            dash.add(run, forKey: "toque.chase")
            light.mask = dash
            canvas.addSublayer(light)
        }
    }

    // MARK: Content

    /// The moving colour of an effect, filling `size`.
    static func content(_ effect: BarEffect, size: CGSize, x0: CGFloat, still: Bool, isBar: Bool) -> CALayer {
        let colors = effect.colors
        let s = effect.speed
        switch effect.kind {
        case .spectrum:
            return band(colors: colors, size: size, x0: x0, still: still, period: isBar ? 560 : 420, gap: false,
                        pointsPerSecond: 70 * s)
        case .wave:
            return band(colors: colors, size: size, x0: x0, still: still, period: CGFloat(colors.count) * 150, gap: true,
                        pointsPerSecond: 150 * s)
        case .chase:
            // On a body or text: a narrow bright sweep that crosses the bar, one colour per pass.
            return band(colors: colors, size: size, x0: x0, still: still, period: CGFloat(colors.count) * 460, gap: true,
                        pointsPerSecond: 300 * s, bandWidth: 0.18)
        case .breathing:
            return breathing(colors: colors, size: size, still: still, speed: s, underglow: isBar)
        case .aurora:
            return aurora(colors: colors, size: size, x0: x0, still: still, speed: s, isBar: isBar)
        case .starlight:
            return starlight(colors: colors, size: size, x0: x0, still: still, speed: s)
        case .ripple, .reactive, .none:
            let flash = CALayer()
            flash.frame = CGRect(origin: .zero, size: size)
            flash.opacity = 0
            return flash
        }
    }

    /// Colours side by side that slide to the right: a smooth rainbow (`gap` false) or soft bands with dark
    /// between them. The gradient is wide enough for any bar and repeats seamlessly every `period` points.
    private static func band(colors: [NSColor], size: CGSize, x0: CGFloat, still: Bool, period: CGFloat, gap: Bool,
                             pointsPerSecond: CGFloat, bandWidth: CGFloat = 0.5) -> CALayer {
        let layer = CAGradientLayer()
        layer.startPoint = CGPoint(x: 0, y: 0.5)
        layer.endPoint = CGPoint(x: 1, y: 0.5)
        let covered = max(size.width, 1200)
        let repeats = Int(ceil((covered + 2 * period) / period)) + 1
        let width = CGFloat(repeats) * period
        var stops: [CGColor] = []
        var locations: [NSNumber] = []
        let n = colors.count
        for k in 0 ..< repeats {
            for (i, color) in colors.enumerated() {
                let start = (CGFloat(k) * period + CGFloat(i) * period / CGFloat(n)) / width
                let step = period / CGFloat(n) / width
                if gap {
                    let half = step * bandWidth / 2
                    let middle = start + step / 2
                    stops += [color.withAlphaComponent(0).cgColor, color.cgColor, color.withAlphaComponent(0).cgColor]
                    locations += [middle - half, middle, middle + half].map { NSNumber(value: Double($0)) }
                } else {
                    stops.append(color.cgColor)
                    locations.append(NSNumber(value: Double(start)))
                }
            }
        }
        if !gap, let first = colors.first {
            stops.append(first.cgColor)
            locations.append(1)
        }
        layer.colors = stops
        layer.locations = locations
        let shift = x0.truncatingRemainder(dividingBy: period)
        layer.frame = CGRect(x: -period - (shift < 0 ? shift + period : shift), y: 0, width: width, height: size.height)
        guard !still else { return layer }
        let slide = CABasicAnimation(keyPath: "transform.translation.x")
        slide.fromValue = 0
        slide.toValue = period
        loop(slide, duration: CFTimeInterval(period / max(1, pointsPerSecond)))
        layer.add(slide, forKey: "toque.slide")
        return layer
    }

    /// The colours light up and go out one after another. On the bar it is an underglow rising from the
    /// bottom edge, not a flood.
    private static func breathing(colors: [NSColor], size: CGSize, still: Bool, speed: CGFloat, underglow: Bool) -> CALayer {
        let layer = CALayer()
        layer.frame = CGRect(origin: .zero, size: size)
        layer.backgroundColor = colors[0].cgColor
        if underglow {
            let fade = CAGradientLayer()
            fade.frame = layer.bounds
            fade.colors = [NSColor.black.withAlphaComponent(0.08).cgColor, NSColor.black.withAlphaComponent(0.55).cgColor, NSColor.black.cgColor]
            fade.locations = [0, 0.6, 1]
            fade.startPoint = CGPoint(x: 0.5, y: 1) // top
            fade.endPoint = CGPoint(x: 0.5, y: 0)
            layer.mask = fade
        }
        guard !still else {
            layer.opacity = 0.85
            return layer
        }
        let n = colors.count
        let each = CFTimeInterval(3.2 / speed)
        let tint = CAKeyframeAnimation(keyPath: "backgroundColor")
        tint.values = colors.map(\.cgColor)
        tint.keyTimes = (0 ..< n).map { NSNumber(value: Double($0) / Double(n)) }
        tint.calculationMode = .discrete
        let glow = CAKeyframeAnimation(keyPath: "opacity")
        var values: [Float] = [0.04]
        var times: [NSNumber] = [0]
        for i in 0 ..< n {
            values += [1, 0.04]
            times += [NSNumber(value: (Double(i) + 0.5) / Double(n)), NSNumber(value: Double(i + 1) / Double(n))]
        }
        glow.values = values
        glow.keyTimes = times
        glow.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: values.count - 1)
        let group = CAAnimationGroup()
        group.animations = [tint, glow]
        loop(group, duration: each * CFTimeInterval(n))
        tint.duration = group.duration
        glow.duration = group.duration
        layer.opacity = 0.04
        layer.add(group, forKey: "toque.breathe")
        return layer
    }

    /// Soft clouds of colour that drift and melt into each other.
    private static func aurora(colors: [NSColor], size: CGSize, x0: CGFloat, still: Bool, speed: CGFloat, isBar: Bool) -> CALayer {
        let layer = CALayer()
        layer.frame = CGRect(origin: .zero, size: size)
        let count = isBar ? 5 : 2 // five clouds keep the whole bar lit, whatever the number of colours
        var random = SeededRandom(seed: UInt64(abs(Int(x0))) &+ 7)
        for i in 0 ..< count {
            let color = colors[i % colors.count]
            let blob = CAGradientLayer()
            blob.type = .radial
            blob.colors = [color.cgColor, color.withAlphaComponent(0.42).cgColor, color.withAlphaComponent(0).cgColor]
            blob.locations = [0, 0.42, 1]
            blob.startPoint = CGPoint(x: 0.5, y: 0.5)
            blob.endPoint = CGPoint(x: 1, y: 1)
            let w = isBar ? max(240, size.width * 0.42) : max(40, size.width * 1.25)
            let h = isBar ? max(96, size.height * 3.4) : max(48, size.height * 2.4)
            blob.bounds = CGRect(x: 0, y: 0, width: w, height: h)
            let home = CGPoint(x: (CGFloat(i) + 0.5) / CGFloat(count) * size.width, y: size.height * (0.25 + 0.5 * random.unit))
            blob.position = home
            layer.addSublayer(blob)
            guard !still else { continue }
            let drift = CAKeyframeAnimation(keyPath: "position")
            let reach = isBar ? size.width * 0.32 : size.width * 0.6
            drift.values = (0 ..< 4).map { k -> NSValue in
                let dx = k == 0 ? 0 : (random.unit * 2 - 1) * reach
                let dy = k == 0 ? 0 : (random.unit * 2 - 1) * size.height * 0.6
                return NSValue(point: NSPoint(x: home.x + dx, y: home.y + dy))
            }
            drift.calculationMode = .cubic
            drift.autoreverses = true
            loop(drift, duration: CFTimeInterval((11 + 3.5 * Double(i)) / Double(speed)), offset: Double(i) * 1.7)
            blob.add(drift, forKey: "toque.drift")
            let pulse = CAKeyframeAnimation(keyPath: "opacity")
            pulse.values = [0.55, 1, 0.7, 0.9, 0.55]
            pulse.autoreverses = true
            loop(pulse, duration: CFTimeInterval((7 + 2 * Double(i)) / Double(speed)), offset: Double(i))
            blob.add(pulse, forKey: "toque.pulse")
        }
        return layer
    }

    /// Small points of light that twinkle and come back somewhere else.
    private static func starlight(colors: [NSColor], size: CGSize, x0: CGFloat, still: Bool, speed: CGFloat) -> CALayer {
        let layer = CALayer()
        layer.frame = CGRect(origin: .zero, size: size)
        let area = size.width * size.height
        let count = max(2, min(40, Int((area / 1100).rounded())))
        var random = SeededRandom(seed: UInt64(abs(Int(x0 * 13))) &+ 101)
        for i in 0 ..< count {
            let star = CALayer()
            let side = 4 + random.unit * 5
            star.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            star.contents = Self.dot(colors[i % colors.count])
            star.contentsGravity = .resize
            func place() -> NSValue {
                NSValue(point: NSPoint(x: 2 + random.unit * max(1, size.width - 4), y: 2 + random.unit * max(1, size.height - 4)))
            }
            let first = place()
            star.position = first.pointValue
            layer.addSublayer(star)
            guard !still else {
                star.opacity = Float(0.35 + 0.65 * random.unit)
                continue
            }
            // Three twinkles per cycle, each in a new place; it moves while it is dark.
            let cycles = 3
            let move = CAKeyframeAnimation(keyPath: "position")
            move.values = [first] + (1 ..< cycles).map { _ in place() }
            move.keyTimes = (0 ..< cycles).map { NSNumber(value: Double($0) / Double(cycles)) }
            move.calculationMode = .discrete
            let blink = CAKeyframeAnimation(keyPath: "opacity")
            var values: [Float] = []
            var times: [NSNumber] = []
            for c in 0 ..< cycles {
                let start = Double(c) / Double(cycles)
                let length = 1 / Double(cycles)
                let peak = start + length * (0.15 + 0.5 * Double(random.unit))
                values += [0, 0, 1, 0, 0]
                times += [start, max(start, peak - 0.06 * length * 3), peak, min(start + length, peak + 0.22 * length * 3), start + length]
                    .map { NSNumber(value: min(1, $0)) }
            }
            blink.values = values
            blink.keyTimes = times
            let group = CAAnimationGroup()
            group.animations = [move, blink]
            loop(group, duration: CFTimeInterval((2.4 + 1.8 * random.unit) * Double(cycles) / Double(speed)), offset: Double(random.unit) * 5)
            move.duration = group.duration
            blink.duration = group.duration
            star.opacity = 0
            star.add(group, forKey: "toque.twinkle")
        }
        return layer
    }

    private static var dots: [String: CGImage] = [:]

    /// A soft round point of light: white-hot in the middle, the colour around it, fading out. Cached per colour,
    /// so a star is one plain layer with an image (no mask, nothing drawn off screen).
    static func dot(_ color: NSColor) -> CGImage? {
        let key = color.hexString
        if let cached = dots[key] { return cached }
        let side = 32
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let gradient = CGGradient(colorsSpace: space,
                                        colors: [NSColor.white.cgColor, color.cgColor, color.withAlphaComponent(0.35).cgColor,
                                                 color.withAlphaComponent(0).cgColor] as CFArray,
                                        locations: [0, 0.18, 0.45, 1]) else { return nil }
        let c = CGPoint(x: side / 2, y: side / 2)
        ctx.drawRadialGradient(gradient, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(side) / 2, options: [])
        let image = ctx.makeImage()
        dots[key] = image
        return image
    }

    /// Repeats forever from the shared start, shifted by `offset` seconds.
    static func loop(_ animation: CAAnimation, duration: CFTimeInterval, offset: CFTimeInterval = 0) {
        animation.duration = max(0.05, duration)
        animation.repeatCount = .infinity
        animation.beginTime = EffectRegistry.epoch
        animation.timeOffset = offset.truncatingRemainder(dividingBy: max(0.05, duration))
        animation.isRemovedOnCompletion = false
        if animation.timingFunction == nil, !(animation is CAKeyframeAnimation) {
            animation.timingFunction = CAMediaTimingFunction(name: .linear)
        }
    }
}

/// Small deterministic random numbers, so a button keeps its stars and clouds when it is rebuilt.
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }

    /// 0..<1
    var unit: CGFloat {
        mutating get {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return CGFloat(state % 10000) / 10000
        }
    }
}

// MARK: - On a button

/// A transparent view on top of a button that carries its effect. It never takes touches. For effects on the
/// fill or the text it also shows the button's text and icons, rendered by the button into an image, so the
/// fill can glow under them and the text can be filled with moving colour.
final class ButtonEffectOverlay: NSView, EffectHosting {
    var effect: BarEffect {
        didSet { if oldValue != effect { rebuildEffect() } }
    }

    /// The button's body: where its fill and outline are.
    var shape: () -> (body: CGRect, radius: CGFloat, ring: CGFloat)? = { nil }

    private let host = CALayer()
    private let glyphLayer = CALayer()
    private var layers: EffectLayerSet?
    private var glyph: CGImage?
    private var builtSize: CGSize = .zero
    private var occlusion: NSObjectProtocol?
    private var hiddenWindow = false

    /// Text and icons are drawn here (not by the button) when the effect lights the fill or the text.
    var drawsGlyph: Bool { effect.isActive && (effect.target == .buttons || effect.target == .text) }

    init(effect: BarEffect) {
        self.effect = effect
        super.init(frame: .zero)
        layer = host
        wantsLayer = true
        host.masksToBounds = false
        autoresizingMask = [.width, .height]
        glyphLayer.contentsGravity = .resize
        host.addSublayer(glyphLayer)
        EffectRegistry.register(self)
    }

    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func hitTest(_: NSPoint) -> NSView? { nil }
    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { false }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if abs(newSize.width - builtSize.width) > 0.5 || abs(newSize.height - builtSize.height) > 0.5 { rebuildEffect() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        watchOcclusion()
        rebuildEffect()
        // Once laid out in the bar, the position (and so the phase) is known.
        DispatchQueue.main.async { [weak self] in self?.rebuildEffect() }
    }

    /// The button's text and icons, as drawn by its cell.
    func setGlyph(_ image: CGImage?) {
        glyph = image
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glyphLayer.frame = bounds
        glyphLayer.contents = image
        layers?.updateGlyph(image)
        CATransaction.commit()
    }

    func flash(color: NSColor, delay: CFTimeInterval) {
        layers?.flash(color: color, delay: delay)
    }

    func rebuildEffect() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        layers?.root.removeFromSuperlayer()
        layers = nil
        builtSize = bounds.size
        glyphLayer.frame = bounds
        glyphLayer.isHidden = !drawsGlyph
        guard window != nil, bounds.width > 2, bounds.height > 2, effect.isActive else { return }
        let shape: EffectShape
        switch effect.target {
        case .text:
            shape = .glyph
        case .buttons, .background:
            guard let body = self.shape() else { return }
            shape = .body(body.body, radius: body.radius)
        case .borders:
            guard let body = self.shape() else { return }
            shape = .ring(body.body, radius: body.radius, width: body.ring)
        }
        let still = EffectRegistry.isStill || hiddenWindow
        let set = EffectLayerSet(effect: effect, size: bounds.size, x0: positionInBar, still: still, shape: shape, isBar: false, glyph: glyph)
        if effect.target == .buttons {
            host.insertSublayer(set.root, below: glyphLayer)
        } else {
            host.addSublayer(set.root)
        }
        layers = set
    }

    /// Where the button starts on its bar, in bar points.
    private var positionInBar: CGFloat {
        guard let root = BarRoot.of(self) else { return 0 }
        return convert(NSPoint.zero, to: root).x
    }

    /// A hidden window (the bar on screen tucked away) holds a still frame.
    private func watchOcclusion() {
        if let occlusion = occlusion { NotificationCenter.default.removeObserver(occlusion) }
        occlusion = nil
        hiddenWindow = false
        guard let window = window else { return }
        occlusion = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main) { [weak self] _ in
            guard let self = self, let window = self.window else { return }
            let hidden = !window.occlusionState.contains(.visible)
            if hidden != self.hiddenWindow {
                self.hiddenWindow = hidden
                self.rebuildEffect()
            }
        }
    }

    deinit {
        if let occlusion = occlusion { NotificationCenter.default.removeObserver(occlusion) }
    }
}

// MARK: - Behind the bar

/// The layer behind a bar's items: the background gradient, the pattern and the bar-wide effect. A view of
/// its own at the bottom of the bar's root view, never taking touches.
final class BarBackdropView: NSView, EffectHosting {
    private let gradient: [NSColor]?
    private let angle: CGFloat
    private let effect: BarEffect?
    private let drawPattern: ((CALayer) -> Void)?
    private let host = CALayer()
    private let gradientLayer = CAGradientLayer()
    private let patternLayer = CALayer()
    private var layers: EffectLayerSet?
    private var builtSize: CGSize = .zero
    private var occlusion: NSObjectProtocol?
    private var hiddenWindow = false

    init(gradient: [NSColor]?, angle: CGFloat, effect: BarEffect?, pattern: ((CALayer) -> Void)?) {
        self.gradient = gradient
        self.angle = angle
        self.effect = effect
        drawPattern = pattern
        super.init(frame: .zero)
        layer = host
        wantsLayer = true
        host.masksToBounds = true
        host.addSublayer(gradientLayer)
        host.addSublayer(patternLayer)
        if let colors = gradient, !colors.isEmpty {
            gradientLayer.colors = (colors.count == 1 ? colors + colors : colors).map(\.cgColor)
            let points = GradientGeometry.points(angle: angle)
            gradientLayer.startPoint = points.start
            gradientLayer.endPoint = points.end
        } else {
            gradientLayer.isHidden = true
        }
        EffectRegistry.register(self)
    }

    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func hitTest(_: NSPoint) -> NSView? { nil }
    override var isOpaque: Bool { false }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if abs(newSize.width - builtSize.width) > 0.5 || abs(newSize.height - builtSize.height) > 0.5 { rebuildEffect() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let occlusion = occlusion { NotificationCenter.default.removeObserver(occlusion) }
        occlusion = nil
        hiddenWindow = false
        if let window = window {
            occlusion = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main) { [weak self] _ in
                guard let self = self, let window = self.window else { return }
                let hidden = !window.occlusionState.contains(.visible)
                if hidden != self.hiddenWindow {
                    self.hiddenWindow = hidden
                    self.rebuildEffect()
                }
            }
        }
        rebuildEffect()
    }

    func rebuildEffect() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        builtSize = bounds.size
        gradientLayer.frame = bounds
        patternLayer.frame = bounds
        patternLayer.sublayers?.forEach { $0.removeFromSuperlayer() }
        drawPattern?(patternLayer)
        layers?.root.removeFromSuperlayer()
        layers = nil
        guard window != nil, bounds.width > 2, bounds.height > 2, let effect = effect, effect.isActive else { return }
        let still = EffectRegistry.isStill || hiddenWindow
        let set = EffectLayerSet(effect: effect, size: bounds.size, x0: 0, still: still, shape: .rect, isBar: true, glyph: nil)
        host.addSublayer(set.root)
        layers = set
    }

    /// Ripple: a ring of light that leaves the finger. Reactive: a glow behind the touched button. In a still
    /// frame both only fade, without moving.
    func touched(at point: NSPoint, item: NSRect) {
        guard let effect = effect, effect.isActive, window != nil, let parent = layers?.root else { return }
        guard effect.kind == .ripple || effect.kind == .reactive else { return }
        let color = EffectRegistry.nextColor(of: effect)
        let still = EffectRegistry.isStill
        let now = parent.convertTime(CACurrentMediaTime(), from: nil)

        let glow = CAGradientLayer()
        glow.type = .radial
        glow.colors = [color.cgColor, color.withAlphaComponent(0.35).cgColor, color.withAlphaComponent(0).cgColor]
        glow.locations = [0, 0.35, 1]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        let glowWidth = max(90, item.width * 1.9)
        glow.bounds = CGRect(x: 0, y: 0, width: glowWidth, height: 84)
        glow.position = effect.kind == .reactive ? CGPoint(x: item.midX, y: item.midY) : point
        glow.opacity = 0
        parent.addSublayer(glow)
        var spawned: [CALayer] = [glow]

        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0, 1, 0]
        fade.keyTimes = [0, 0.08, 1]
        fade.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(controlPoints: 0.2, 0, 0.2, 1)]
        let life = CFTimeInterval((effect.kind == .reactive ? 1.1 : 0.9) / effect.speed)
        fade.duration = life
        fade.beginTime = now
        glow.add(fade, forKey: "toque.flash")

        if effect.kind == .ripple, !still {
            // The wavefront grows by its path, so its line stays thin (a scaled layer would scale the line
            // too): a soft wide band with a bright edge, the colour left faintly behind it.
            let reach: CGFloat = 300
            func circle(_ radius: CGFloat) -> CGPath {
                CGPath(ellipseIn: CGRect(x: reach - radius, y: reach - radius, width: 2 * radius, height: 2 * radius), transform: nil)
            }
            for (width, alpha, fill) in [(CGFloat(9), CGFloat(0.32), CGFloat(0.1)), (CGFloat(1.5), CGFloat(1), CGFloat(0))] {
                let ring = CAShapeLayer()
                ring.frame = CGRect(x: point.x - reach, y: point.y - reach, width: 2 * reach, height: 2 * reach)
                ring.path = circle(reach)
                ring.fillColor = color.withAlphaComponent(fill).cgColor
                ring.strokeColor = color.withAlphaComponent(alpha).cgColor
                ring.lineWidth = width
                ring.opacity = 0
                parent.addSublayer(ring)
                spawned.append(ring)
                let grow = CABasicAnimation(keyPath: "path")
                grow.fromValue = circle(6)
                grow.toValue = circle(reach)
                grow.timingFunction = CAMediaTimingFunction(controlPoints: 0.1, 0.6, 0.3, 1)
                let ringFade = CAKeyframeAnimation(keyPath: "opacity")
                ringFade.values = [0, 1, 0]
                ringFade.keyTimes = [0, 0.06, 1]
                let group = CAAnimationGroup()
                group.animations = [grow, ringFade]
                group.duration = life
                grow.duration = life
                ringFade.duration = life
                group.beginTime = now
                ring.add(group, forKey: "toque.ripple")
            }
            glow.bounds.size.width = 70
            glow.bounds.size.height = 70
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + life + 0.1) {
            spawned.forEach { $0.removeFromSuperlayer() }
        }
    }

    deinit {
        if let occlusion = occlusion { NotificationCenter.default.removeObserver(occlusion) }
    }
}
