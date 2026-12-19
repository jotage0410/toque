//
//  CustomSlider.swift
//  Toque
//
//  Created by Anton Palgunov on 15/04/2018.
//  Copyright © 2018 Anton Palgunov. All rights reserved.
//

import AppKit

class CustomSliderCell: NSSliderCell {
    /// Template knobs (the outline icons) are stored pre-tinted white: drawn as-is they are black and
    /// disappear on the black Touch Bar. Colour images are kept unchanged.
    var knobImage: NSImage! {
        didSet { knobImage = Self.touchBarKnob(knobImage, color: knobColor) }
    }

    /// Colour of the value part of the track; nil keeps the light grey.
    var trackColor: NSColor?
    /// Colour of the rest of the track; nil keeps the dark grey.
    var trackBackground: NSColor?
    /// Fill behind the knob icon, which keeps it readable over the track: should match what is behind the slider.
    var knobBackground: NSColor?
    /// Colour of a template knob icon; nil keeps it white. Applies to the knob set after it.
    var knobColor: NSColor = .white
    /// Elástica: the pins, the outline and the number (the theme's text colour); nil keeps the near-white.
    var textColor: NSColor?
    /// Elástica: the pill's fill under the finger (the theme's accent); nil uses the track colour.
    var accentColor: NSColor?
    /// A knob and a track that follow the theme's material: a glass knob on a glass bar. Nil keeps the others.
    var material: ButtonMaterial?
    /// The material knob: a capsule this wide, holding the knob icon.
    static let materialKnobWidth: CGFloat = 30
    private var drawsMaterial: Bool { material != nil && !elastic }

    /// didSet does not run for assignments inside this class's own initializers, so init(knob:) calls this too.
    private static func touchBarKnob(_ image: NSImage?, color: NSColor = .white) -> NSImage? {
        guard let image = image, image.isTemplate else { return image }
        return IconLibrary.tinted(image, color: color)
    }
    private var _currentKnobRect: NSRect!
    private var _barRect: NSRect!

    // Elástica: a rubber band between two pins that thins as it stretches, and a pill with the number that
    // fills yellow under the finger and wobbles when let go.
    private var elastic: Bool { TouchBarMotion.style == .elastica }
    private var tracking = false
    private var releasedAt: CFTimeInterval = 0
    private var releaseTimer: Timer?

    override func startTracking(at startPoint: NSPoint, in controlView: NSView) -> Bool {
        tracking = true
        controlView.needsDisplay = true
        return super.startTracking(at: startPoint, in: controlView)
    }

    override func stopTracking(last lastPoint: NSPoint, current stopPoint: NSPoint, in controlView: NSView, mouseIsUp flag: Bool) {
        super.stopTracking(last: lastPoint, current: stopPoint, in: controlView, mouseIsUp: flag)
        tracking = false
        guard elastic else { return }
        releasedAt = CACurrentMediaTime()
        releaseTimer?.invalidate()
        let length = TouchBarMotion.palco ? 0.6 : 0.5
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self, weak controlView] timer in
            controlView?.needsDisplay = true
            if let self = self, CACurrentMediaTime() - self.releasedAt > length { timer.invalidate() }
        }
        RunLoop.main.add(timer, forMode: .common)
        releaseTimer = timer
    }

    /// The pill is a fixed width (fits "100%"), so it never jitters as the digits change, and it is also the knob
    /// width AppKit uses to turn the finger's position into a value: the pill stays under the finger.
    private static let pillWidth: CGFloat = 46

    /// Palco: the knob is the mascot, 32 pt wide.
    private var knobWidth: CGFloat { TouchBarMotion.palco ? Boa.largura : Self.pillWidth }

    override var knobThickness: CGFloat {
        elastic ? knobWidth : drawsMaterial ? Self.materialKnobWidth : super.knobThickness
    }

    override func knobRect(flipped: Bool) -> NSRect {
        guard elastic || drawsMaterial, let view = controlView else { return super.knobRect(flipped: flipped) }
        let width = elastic ? knobWidth : Self.materialKnobWidth
        let bar = barRect(flipped: flipped)
        let range = max(maxValue - minValue, 1)
        let v = CGFloat(min(1, max(0, (doubleValue - minValue) / range)))
        return NSRect(x: bar.minX + v * (bar.width - width), y: 0, width: width, height: view.bounds.height)
    }

    // MARK: Material: a thin track and a knob made of the bar's material

    private func drawMaterialTrack() {
        guard let view = controlView, let m = material else { return }
        let bar = barRect(flipped: view.isFlipped)
        let knob = knobRect(flipped: view.isFlipped)
        let midY = view.bounds.midY
        let track = NSRect(x: bar.minX + 2, y: midY - 1.5, width: max(0, bar.width - 4), height: 3)
        (trackBackground ?? (m.dark ? NSColor.white.withAlphaComponent(0.16) : NSColor.black.withAlphaComponent(0.12))).setFill()
        NSBezierPath(roundedRect: track, xRadius: 1.5, yRadius: 1.5).fill()
        let value = NSRect(x: track.minX, y: track.minY, width: max(0, knob.midX - track.minX), height: track.height)
        (trackColor ?? (m.dark ? NSColor.white.withAlphaComponent(0.88) : NSColor.black.withAlphaComponent(0.72))).setFill()
        NSBezierPath(roundedRect: value, xRadius: 1.5, yRadius: 1.5).fill()
    }

    private func drawMaterialKnob() {
        guard let view = controlView, var m = material else { return }
        let knob = knobRect(flipped: view.isFlipped)
        let height = min(24, max(12, view.bounds.height - 2))
        let frame = NSRect(x: knob.minX, y: view.bounds.midY - height / 2, width: knob.width, height: height)
        m.inset = 0
        m.cornerRadius = height / 2
        m.shadow = max(m.shadow, 0.25)
        // A knob always covers the track under it: an outline material gets the bar's colour inside.
        if m.fill.isEmpty || m.fill.allSatisfy({ $0.alphaComponent < 0.35 }) {
            let base = knobBackground ?? (m.dark ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.95, alpha: 1))
            m.fill = [base] + m.fill
            if m.fill.count > 1 {
                // Opaque base under the glass: draw it first, then the material on top.
                var base = m
                base.fill = [m.fill[0]]
                base.border = []
                base.highlight = 0
                MaterialRenderer.draw(base, in: frame, flipped: view.isFlipped, pressed: false)
                m.fill.removeFirst()
                m.shadow = 0
            }
        }
        MaterialRenderer.draw(m, in: frame, flipped: view.isFlipped, pressed: tracking)
        if let image = knobImage {
            let side = min(image.size.height, height - 5)
            let width = image.size.width * side / max(image.size.height, 1)
            let rect = NSRect(x: frame.midX - width / 2, y: frame.midY - side / 2, width: width, height: side)
            image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
    }

    // MARK: Palco: the mascot walks on a highlighted rubber band

    /// The volume slider shows the sound marks on the megaphone; the brightness one does not.
    var showsSound = true
    private var lastValue: CGFloat = -1
    private var movedAt: CFTimeInterval = 0
    private var walksLeft = false
    private var settleTimer: Timer?

    private func drawPalco() {
        guard let view = controlView, let ctx = NSGraphicsContext.current?.cgContext else { return }
        let flipped = view.isFlipped
        let h = view.bounds.height
        let bar = barRect(flipped: flipped)
        let ink = Palco.tinta
        let range = max(maxValue - minValue, 1)
        let v = CGFloat(min(1, max(0, (doubleValue - minValue) / range)))
        let now = CACurrentMediaTime()
        // Measured from the top (y down) as in the atelier, turned for an unflipped view.
        func rect(_ x: CGFloat, _ top: CGFloat, _ w: CGFloat, _ height: CGFloat) -> NSRect {
            NSRect(x: x, y: flipped ? top : h - top - height, width: w, height: height)
        }
        func point(_ x: CGFloat, _ top: CGFloat) -> NSPoint { NSPoint(x: x, y: flipped ? top : h - top) }

        let floor = h - 4.75 // the band, 25.25 pt down a 30 pt bar
        let left = bar.minX, right = bar.maxX
        let knob = Boa.largura
        let cx = left + knob / 2 + v * (bar.width - knob)

        // While the finger drags, he faces the way he is pulled and his legs walk.
        if lastValue >= 0, abs(v - lastValue) > 0.0005, tracking {
            walksLeft = v < lastValue
            movedAt = now
            settleTimer?.invalidate()
            let settle = Timer(timeInterval: 0.18, repeats: false) { [weak view] _ in view?.needsDisplay = true }
            RunLoop.main.add(settle, forMode: .common)
            settleTimer = settle
        }
        lastValue = v
        let walking = tracking && now - movedAt < 0.16

        // Let go: the band trembles and he bounces.
        let t = releasedAt > 0 ? now - releasedAt : 1
        var tremor: CGFloat = 1
        if t < 0.5 {
            let keys: [(Double, CGFloat)] = [(0, 1), (0.15, 1.9), (0.3, 0.5), (0.45, 1.45), (0.6, 0.8), (0.78, 1.12), (1, 1)]
            let k = t / 0.5
            if let i = keys.firstIndex(where: { $0.0 >= k }), i > 0 {
                let (k0, a) = keys[i - 1], (k1, b) = keys[i]
                tremor = a + (b - a) * CGFloat((k - k0) / (k1 - k0))
            }
        }
        let bounce = t < 0.55 ? CGFloat(exp(-t / 0.1) * cos(2 * .pi * 2.6 * t)) : 0

        // The highlight up to the value, the hairline, the band that thins as it stretches, the ruler and the pins.
        let marker = NSBezierPath()
        let gw = max(0, cx - left), gTop = floor - 10.75, gh: CGFloat = 11
        marker.move(to: point(left, gTop + 0.12 * gh))
        marker.line(to: point(left + gw, gTop))
        marker.line(to: point(left + 0.994 * gw, gTop + 0.88 * gh))
        marker.line(to: point(left, gTop + gh))
        marker.close()
        Palco.amarelo.setFill()
        if gw > 1 { marker.fill() }
        ink.withAlphaComponent(0.25).setFill()
        rect(left, floor - 0.75, right - left, 1.5).fill()
        let thickness = max(1, (4.6 - 3.2 * v) * tremor)
        ink.setFill()
        NSBezierPath(roundedRect: rect(left, floor - thickness / 2, gw, thickness), xRadius: min(3, thickness / 2), yRadius: min(3, thickness / 2)).fill()
        ink.withAlphaComponent(0.3).setFill()
        for i in 0 ..< 10 { rect(left + CGFloat(i) * (right - left) / 10, floor - 2.25, 1.2, 4).fill() }
        ink.setFill()
        NSBezierPath(ovalIn: rect(left - 2.5, floor - 2.5, 5, 5)).fill()
        NSBezierPath(ovalIn: rect(right - 2.5, floor - 2.5, 5, 5)).fill()

        // The number he shouts, beside him; near the end it moves to his other side and he turns round.
        let number = NSMutableAttributedString(string: "\(Int((v * 100).rounded()))", attributes: [
            .font: Palco.bricolage(14), .kern: -0.42, .foregroundColor: ink,
        ])
        number.append(NSAttributedString(string: "%", attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 8.5, weight: .semibold),
            .foregroundColor: ink.withAlphaComponent(0.7),
            .baselineOffset: 3,
        ]))
        let size = number.size()
        let nearEnd = cx + knob / 2 + 3 + size.width > right
        let numberX = nearEnd ? cx - knob / 2 - 3 - size.width : cx + knob / 2 + 3
        number.draw(at: flipped ? NSPoint(x: numberX, y: 1.5) : NSPoint(x: numberX, y: h - 1.5 - size.height))

        // The mascot, standing on the band.
        let mac = PalcoMac.shared
        let muted = showsSound && mac.mudo
        let level = muted ? 0 : v
        var pose = Boa.Pose()
        pose.passo = walking ? 24 * CGFloat(sin(2 * .pi * now / 0.52)) : 0
        let marks = level < 0.04 ? 0 : level < 0.4 ? 1 : level < 0.75 ? 2 : 3
        pose.somVisivel = showsSound ? [marks >= 2, marks >= 1, marks >= 3] : [false, false, false]
        pose.mudo = muted
        pose.boca = showsSound && level > 0.9
        let brightness = showsSound ? mac.brilho : v
        pose.olho = brightness < 0.2 ? .sono : brightness > 0.94 ? .estrela : .normal
        let facesLeft = tracking && now - movedAt < 0.6 ? walksLeft : nearEnd

        ctx.saveGState()
        let top = floor + 0.25 - Boa.altura
        if flipped {
            ctx.translateBy(x: cx - knob / 2, y: top)
        } else {
            ctx.translateBy(x: cx - knob / 2, y: h - top)
            ctx.scaleBy(x: 1, y: -1)
        }
        ctx.translateBy(x: knob / 2, y: Boa.altura)
        ctx.scaleBy(x: (1 + 0.2 * bounce) * (facesLeft ? -1 : 1), y: 1 - 0.18 * bounce)
        ctx.translateBy(x: -knob / 2, y: -Boa.altura)
        ctx.scaleBy(x: Boa.escala, y: Boa.escala)
        ctx.translateBy(x: -Boa.caixa.minX, y: -Boa.caixa.minY)
        Boa.desenhar(ctx, pose: pose)
        ctx.restoreGState()
    }

    private func drawElastic() {
        guard let view = controlView else { return }
        let bar = barRect(flipped: view.isFlipped)
        // The theme's colours, so a light theme gets dark pins and a dark number; the defaults are the
        // Elástica theme's own (yellow on ink, near-white lines).
        let defaultYellow = NSColor(red: 1, green: 0.882, blue: 0.290, alpha: 1)
        let yellow = trackColor ?? accentColor ?? defaultYellow
        let held = accentColor ?? trackColor ?? defaultYellow
        let paper = textColor ?? NSColor(red: 0.965, green: 0.973, blue: 0.945, alpha: 1)
        let ink = knobBackground ?? .black
        let hairline = trackBackground ?? paper.withAlphaComponent(0.24)
        let range = max(maxValue - minValue, 1)
        let v = CGFloat(min(1, max(0, (doubleValue - minValue) / range)))
        let midY = view.bounds.midY

        // The whole control is redrawn on every change (CustomSlider.setNeedsDisplay): clear it first, so no
        // earlier pill or band is left behind.
        ink.setFill()
        view.bounds.fill()

        // After release, a short soft wobble: the band trembles a little and the pill settles.
        let t = releasedAt > 0 ? CACurrentMediaTime() - releasedAt : 1
        let settle = t < 0.45 ? CGFloat(exp(-t / 0.09)) : 0
        let tremor = 1 + 0.45 * settle * CGFloat(sin(2 * .pi * 7 * t))
        let wobble = settle * CGFloat(cos(2 * .pi * 4 * t))

        let width = Self.pillWidth * (1 + 0.06 * wobble)
        let height = min(22, view.bounds.height - 1) * (1 - 0.06 * wobble)
        let centerX = bar.minX + Self.pillWidth / 2 + v * (bar.width - Self.pillWidth)

        // Pins at both ends, the stretched part yellow and thinner the further it goes, the rest a hairline.
        paper.setFill()
        NSBezierPath(ovalIn: NSRect(x: bar.minX - 3, y: midY - 3, width: 6, height: 6)).fill()
        NSBezierPath(ovalIn: NSRect(x: bar.maxX - 3, y: midY - 3, width: 6, height: 6)).fill()
        hairline.setFill()
        NSRect(x: centerX, y: midY - 0.75, width: max(0, bar.maxX - centerX), height: 1.5).fill()
        let thickness = max(1, (5 - v * 3.4) * tremor)
        yellow.setFill()
        NSBezierPath(roundedRect: NSRect(x: bar.minX, y: midY - thickness / 2, width: max(0, centerX - bar.minX), height: thickness),
                     xRadius: thickness / 2, yRadius: thickness / 2).fill()

        // The pill: outlined at rest, filled yellow while the finger holds it.
        let pill = NSRect(x: centerX - width / 2, y: midY - height / 2, width: width, height: height)
        let shape = NSBezierPath(roundedRect: pill.insetBy(dx: 0.8, dy: 0.8), xRadius: height / 2, yRadius: height / 2)
        (tracking ? held : ink).setFill()
        shape.fill()
        shape.lineWidth = 1.6
        (tracking ? held : paper).setStroke()
        shape.stroke()

        // On the fill, whichever of the bar's two colours reads better (ink on yellow, paper on a dark accent).
        let color = tracking ? Self.readable(on: held, ink, paper) : paper
        let text = NSMutableAttributedString(string: "\(Int((v * 100).rounded()))", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .heavy),
            .foregroundColor: color,
        ])
        text.append(NSAttributedString(string: "%", attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 8, weight: .semibold),
            .foregroundColor: color.withAlphaComponent(0.7),
        ]))
        let size = text.size()
        text.draw(at: NSPoint(x: pill.midX - size.width / 2, y: pill.midY - size.height / 2))
    }

    /// The one of `a` and `b` with more contrast against `background`.
    static func readable(on background: NSColor, _ a: NSColor, _ b: NSColor) -> NSColor {
        func luminance(_ color: NSColor) -> CGFloat {
            guard let c = color.usingColorSpace(.sRGB) else { return 0 }
            func linear(_ v: CGFloat) -> CGFloat { v <= 0.039_28 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(c.redComponent) + 0.7152 * linear(c.greenComponent) + 0.0722 * linear(c.blueComponent)
        }
        func contrast(_ x: NSColor, _ y: NSColor) -> CGFloat {
            let (l1, l2) = (luminance(x), luminance(y))
            return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
        }
        return contrast(a, background) >= contrast(b, background) ? a : b
    }

    required init(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
    }

    override init() {
        super.init()
    }

    init(knob: NSImage?) {
        super.init()
        knobImage = Self.touchBarKnob(knob)
    }

    override func drawKnob(_ knobRect: NSRect) {
        if elastic, TouchBarMotion.palco {
            drawPalco()
            return
        }
        if elastic {
            drawElastic()
            return
        }
        if drawsMaterial {
            drawMaterialTrack()
            drawMaterialKnob()
            return
        }
        if knobImage == nil {
            super.drawKnob(knobRect)
            return
        }

        _currentKnobRect = knobRect
        drawBar(inside: _barRect, flipped: true)

        // A Touch Bar slider is only ~19 pt high (measured on an M1); a 24 pt icon drawn at its natural size
        // from y+3 was cut off at the bottom. Fit the knob to the control's height and centre it vertically;
        // the horizontal travel formula is unchanged, only it uses the drawn width.
        let height = controlView?.bounds.height ?? knobRect.height
        let side = min(knobImage.size.height, max(height - 2, 1))
        let width = knobImage.size.width * side / max(knobImage.size.height, 1)
        let x = (knobRect.origin.x * (_barRect.size.width - (width - knobRect.size.width)) / _barRect.size.width) + 1
        let y = (height - side) / 2

        // Clear the track under the knob so the white icon stays readable over the bright active part.
        let knobFrame = NSRect(x: x, y: y, width: width, height: side)
        (knobBackground ?? .black).setFill()
        NSBezierPath(roundedRect: knobFrame.insetBy(dx: -2, dy: 0), xRadius: 4, yRadius: 4).fill()
        knobImage.draw(
            in: knobFrame,
            from: .zero,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: true,
            hints: nil
        )
    }

    override func drawBar(inside aRect: NSRect, flipped _: Bool) {
        _barRect = aRect
        if elastic || drawsMaterial { return } // drawn with the knob, which knows where the band ends

        let barRadius = CGFloat(2)

        var bgRect = aRect
        bgRect.size.height = CGFloat(4)

        // Inactive track (right of the knob) dark, active part (the value) bright, like the system sliders'
        // filled track; it used to be the other way round.
        let bg = NSBezierPath(roundedRect: bgRect, xRadius: barRadius, yRadius: barRadius)
        (trackBackground ?? NSColor(white: 0.3, alpha: 1)).setFill()
        bg.fill()

        var activeRect = bgRect

        activeRect.size.width = CGFloat((Double(bgRect.size.width) / (maxValue - minValue)) * doubleValue)
        let active = NSBezierPath(roundedRect: activeRect, xRadius: barRadius, yRadius: barRadius)
        (trackColor ?? NSColor(white: 0.85, alpha: 1)).setFill()
        active.fill()
    }
}

class CustomSlider: NSSlider {
    var currentValue: CGFloat = 0

    /// When the user last moved the slider. The widgets poll or observe the system value; applying that
    /// while a finger is on the slider made the knob jump back to a value that was already outdated.
    private var lastUserChange = Date.distantPast

    /// How long after the last user movement system values are ignored. Long enough to cover the
    /// brightness ramp and the CoreAudio notification delay after a drag ends.
    static let userChangeHoldTime: TimeInterval = 1.0

    override func sendAction(_ action: Selector?, to target: Any?) -> Bool {
        // The cell sends the action for every movement of a continuous slider, so this marks user input only.
        lastUserChange = Date()
        return super.sendAction(action, to: target)
    }

    /// Shows a value read from the system, unless the user is moving the slider or the value is unchanged
    /// (which would only redraw it).
    func showSystemValue(_ value: Float) {
        guard Date().timeIntervalSince(lastUserChange) > Self.userChangeHoldTime,
              abs(floatValue - value) >= 0.5 else { return }
        floatValue = value
    }

    /// Palco: the whole bar height, for the mascot standing on the band.
    override var intrinsicContentSize: NSSize {
        var size = super.intrinsicContentSize
        if TouchBarMotion.palco { size.height = TouchBarMetrics.height }
        return size
    }

    override func setNeedsDisplay(_ invalidRect: NSRect) {
        // The Elástica slider draws a pill and a band wider than the system knob: redrawing only the knob's
        // area left copies of them behind (a ghost trail while dragging). The material knob has a shadow and a
        // value track that also reach past the knob.
        let wide = TouchBarMotion.style == .elastica || (cell as? CustomSliderCell)?.material != nil
        super.setNeedsDisplay(wide ? bounds : invalidRect)
    }

    override func awakeFromNib() {
        super.awakeFromNib()
        if (cell?.isKind(of: CustomSliderCell.self)) == false {
            let cell: CustomSliderCell = CustomSliderCell()
            self.cell = cell
        }
    }

    convenience init(knob: NSImage) {
        self.init()
        cell = CustomSliderCell(knob: knob)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    /// An NSSlider has no intrinsic width, so on the Touch Bar a slider without a preset "width" collapsed
    /// to ~2 pt and looked missing (measured on an M1). This default sits below the required constraint
    /// that a preset "width" installs (TouchBarController setWidth), so an explicit width still wins.
    static let defaultTouchBarWidth: CGFloat = 150

    func applyDefaultTouchBarWidth() {
        let constraint = widthAnchor.constraint(equalToConstant: CustomSlider.defaultTouchBarWidth)
        constraint.priority = .defaultHigh
        constraint.isActive = true
    }

    /// Replaces the system cell with a CustomSliderCell, keeping range, value, target and action.
    func useCustomCell() {
        let (minimum, maximum, value) = (minValue, maxValue, doubleValue)
        let (target, action, continuous) = (self.target, self.action, isContinuous)
        cell = CustomSliderCell()
        minValue = minimum
        maxValue = maximum
        doubleValue = value
        self.target = target
        self.action = action
        isContinuous = continuous
    }

    func knobImage() -> NSImage {
        let cell = self.cell as! CustomSliderCell
        return cell.knobImage
    }

    func setKnobImage(image: NSImage) {
        let cell = self.cell as! CustomSliderCell
        cell.knobImage = image
    }
}
