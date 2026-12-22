//
//  TouchBarItems.swift
//  Toque
//
//  Created by Anton Palgunov on 18/03/2018.
//  Copyright © 2018 Anton Palgunov. All rights reserved.
//

import Cocoa

struct ItemAction {
    typealias TriggerClosure = (() -> Void)?
    
    let trigger: Action.Trigger
    let closure: TriggerClosure
    
    init(trigger: Action.Trigger, _ closure: TriggerClosure) {
        self.trigger = trigger
        self.closure = closure
    }
}

class CustomButtonTouchBarItem: NSCustomTouchBarItem, NSGestureRecognizerDelegate, TouchBarPreviewSource {
    let previewChanges = PreviewChanges()
    private lazy var emptyOutputWidth = view.widthAnchor.constraint(equalToConstant: 0)
    var hidesEmptyOutput = false {
        didSet {
            guard oldValue != hidesEmptyOutput else { return }
            emptyOutputWidth.isActive = hidesEmptyOutput
            previewChanges.send()
        }
    }
    
    /// What a tap does when the preset gives the item no tap of its own.
    var defaultTap: (() -> Void)?

    var actions: [ItemAction] = [] {
        didSet {
            multiClick.isDoubleClickEnabled = actions.filter({ $0.trigger == .doubleTap }).count > 0
            multiClick.isTripleClickEnabled = actions.filter({ $0.trigger == .tripleTap }).count > 0
            longClick.isEnabled = actions.filter({ $0.trigger == .longTap }).count > 0
        }
    }
    var finishViewConfiguration: ()->() = {}
    
    private(set) var button: NSButton!
    private var longClick: LongPressGestureRecognizer!
    private var multiClick: MultiClickGestureRecognizer!

    init(identifier: NSTouchBarItem.Identifier, title: String) {
        attributedTitle = title.defaultTouchbarAttributedString

        super.init(identifier: identifier)
        button = CustomHeightButton(title: title, target: nil, action: nil)

        longClick = LongPressGestureRecognizer(target: self, action: #selector(handleGestureLong))
        longClick.isEnabled = false
        longClick.allowedTouchTypes = .direct
        longClick.delegate = self
        
        multiClick = MultiClickGestureRecognizer(
            target: self,
            action: #selector(handleGestureSingleTap),
            doubleAction: #selector(handleGestureDoubleTap),
            tripleAction: #selector(handleGestureTripleTap)
        )
        multiClick.allowedTouchTypes = .direct
        multiClick.delegate = self
        multiClick.isDoubleClickEnabled = false
        multiClick.isTripleClickEnabled = false

        reinstallButton()
        button.attributedTitle = attributedTitle
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var isBordered: Bool = true {
        didSet {
            reinstallButton()
            if oldValue != isBordered { previewChanges.send() }
        }
    }

    var backgroundColor: NSColor? {
        didSet {
            reinstallButton()
            if oldValue != backgroundColor { previewChanges.send() }
        }
    }

    /// Colour for the whole title, over the colours the item or its script set. Nil keeps them.
    var textColor: NSColor? {
        didSet {
            button?.attributedTitle = styledTitle
            if oldValue != textColor { previewChanges.send() }
        }
    }

    /// Colour for template icons (SF Symbols, bundled icons). Nil keeps them white.
    var iconColor: NSColor? {
        didSet {
            applyImage()
            if attributedTitle.length > 0 { button?.attributedTitle = styledTitle } // inline icons (weather, Pomodoro)
            if oldValue != iconColor { previewChanges.send() }
        }
    }

    /// Outline drawn around the button. Setting it, its width or a corner radius draws the button with
    /// a layer instead of the system bezel, which cannot have either.
    var borderColor: NSColor? {
        didSet { if oldValue != borderColor { reinstallButton(); previewChanges.send() } }
    }

    var borderWidth: CGFloat? {
        didSet { if oldValue != borderWidth { reinstallButton(); previewChanges.send() } }
    }

    var cornerRadius: CGFloat? {
        didSet { if oldValue != cornerRadius { reinstallButton(); previewChanges.send() } }
    }

    var usesLayerStyle: Bool {
        !TouchBarMotion.palco && material == nil && (borderColor != nil || borderWidth != nil || cornerRadius != nil)
    }

    /// A drawn body (glass, frosted, outline, flat, or solid with gradients): replaces the system bezel and the
    /// layer ring. Nil keeps them.
    var material: ButtonMaterial? {
        didSet { if oldValue != material { reinstallButton(); button?.needsDisplay = true; previewChanges.send() } }
    }

    /// Held down by the finger (Elástica): a drawn body lightens.
    private(set) var materialPressed = false

    /// The RGB effect this button carries (on its fill, its outline or its text). Nil: none.
    var effect: BarEffect? {
        didSet {
            guard oldValue != effect else { return }
            updateEffectOverlay()
        }
    }

    private var effectOverlay: ButtonEffectOverlay?

    private func updateEffectOverlay() {
        guard let button = button as? CustomHeightButton else { return }
        if let effect = effect {
            let overlay = effectOverlay ?? {
                let overlay = ButtonEffectOverlay(effect: effect)
                overlay.shape = { [weak self] in self?.effectShape }
                return overlay
            }()
            overlay.effect = effect
            if overlay.superview !== button {
                overlay.frame = button.bounds
                button.addSubview(overlay)
            }
            effectOverlay = overlay
            button.effectOverlay = overlay
        } else {
            effectOverlay?.removeFromSuperview()
            effectOverlay = nil
            button.effectOverlay = nil
        }
        button.needsDisplay = true
    }

    /// Where the body is, for effects on the fill or the outline: the material's body, the layer ring, or the
    /// system bezel. Nil for a borderless button.
    var effectShape: (body: CGRect, radius: CGFloat, ring: CGFloat)? {
        guard let bounds = button?.bounds, bounds.width > 0 else { return nil }
        if let m = material {
            let body = m.body(in: bounds)
            return (body, m.radius(for: body), max(1.25, m.borderWidth))
        }
        if usesLayerStyle {
            let radius = min(cornerRadius ?? 8, bounds.height / 2)
            return (bounds, radius, max(1.25, borderWidth ?? (borderColor == nil ? 0 : 2)))
        }
        if isBordered || backgroundColor != nil {
            return (bounds.insetBy(dx: 0, dy: 0), 6, 1.25)
        }
        return nil
    }

    // MARK: Palco

    /// What the button is to the bar ("esc", "simbolo", "fechar", "mudo", "siri"): the mascot reacts to it.
    var role: String? {
        didSet {
            if TouchBarMotion.palco, role == "mudo" { watchMac() }
            // The palco draws some of these as a symbol of its own, with no words and no named icon.
            if spokenLabel == nil, let name = role.flatMap(Self.spokenName) { button?.setAccessibilityLabel(name) }
        }
    }

    /// The preset's "label": what VoiceOver says for this button, above all one drawn only with an image.
    var spokenLabel: String? {
        didSet { if let spokenLabel { button?.setAccessibilityLabel(spokenLabel) } }
    }

    /// What VoiceOver says for a button the bar knows by its role.
    static func spokenName(role: String) -> String? {
        switch role {
        case "simbolo": return L10n.tr("Exit Touch Bar")
        case "fechar": return L10n.tr("Close")
        case "mudo": return L10n.tr("Mute")
        case "siri": return "Siri"
        default: return nil
        }
    }

    /// A mango stamp stuck on crooked (the arrow and close in the palco theme): its colour. Set instead of a background.
    var stampColor: NSColor? {
        didSet { button?.needsDisplay = true }
    }

    /// Under the icon, a short line filled to this level (brightness, volume); nil draws none.
    var level: (() -> CGFloat)? {
        didSet { if level != nil { watchMac() } }
    }

    /// The yellow highlight: how much of it shows (0...1), and whether it is leaving to the right.
    private var highlight: CGFloat = 0
    private var highlightLeaving = false
    private var highlightOn = false // latched: the mute button while muted
    private var fingerDown = false
    private var highlightTimer: Timer?
    private var macObserver: NSObjectProtocol?

    private func watchMac() {
        guard macObserver == nil else { return }
        macObserver = NotificationCenter.default.addObserver(forName: PalcoMac.mudou, object: nil, queue: .main) { [weak self] _ in
            self?.macChanged()
        }
        macChanged()
    }

    private func macChanged() {
        if role == "mudo" {
            let on = PalcoMac.shared.mudo
            if on != highlightOn {
                highlightOn = on
                if !fingerDown { moveHighlight(in: on) }
            }
        }
        if level != nil { button?.needsDisplay = true }
    }

    /// The highlight comes in from the left under the finger (0.11 s) and, 0.12 s after it lets go, leaves to the
    /// right (0.26 s), like a marker stroke; latched on, it stays.
    private func moveHighlight(in coming: Bool) {
        highlightTimer?.invalidate()
        let from = highlight
        let start = CACurrentMediaTime()
        let delay: Double = coming ? 0 : 0.12
        let duration: Double = coming ? 0.11 : 0.26
        let curve = coming ? CurvaBezier(p1x: 0.2, p1y: 0.9, p2x: 0.3, p2y: 1) : CurvaBezier(p1x: 0.6, p1y: 0, p2x: 0.8, p2y: 0.3)
        if coming { highlightLeaving = false }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            guard let self = self else { timer.invalidate(); return }
            let t = CACurrentMediaTime() - start - delay
            guard t >= 0 else { return }
            if !coming { self.highlightLeaving = true }
            let inkBefore = self.palcoIconColor
            let k = CGFloat(curve.y(t / duration))
            self.highlight = coming ? from + (1 - from) * k : from * (1 - k)
            if t >= duration {
                self.highlight = coming ? 1 : 0
                if !coming { self.highlightLeaving = false }
                timer.invalidate()
            }
            self.applyImage()
            // The title takes the dark ink while the marker is under it and the theme's ink again once it has
            // left; without this it stayed dark on Palco Night after a press.
            if self.palcoIconColor != inkBefore, self.attributedTitle.length > 0 {
                self.button?.attributedTitle = self.styledTitle
            }
            self.button?.needsDisplay = true
        }
        RunLoop.main.add(timer, forMode: .common)
        highlightTimer = timer
    }

    /// Ink, or the dark green while the highlight is under the icon.
    private var palcoIconColor: NSColor? {
        guard TouchBarMotion.palco, stampColor == nil, highlight > 0.5 || fingerDown else { return nil }
        return Palco.mata
    }

    /// Drawn before the button's own image and title: the stamp, the highlight and the level line.
    func drawPalcoDecorations(in bounds: NSRect, flipped: Bool) {
        // Rects are given from the top (y down) and turned for an unflipped view.
        func rect(_ x: CGFloat, _ top: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
            NSRect(x: x, y: flipped ? top : bounds.height - top - h, width: w, height: h)
        }
        func point(_ x: CGFloat, _ top: CGFloat) -> NSPoint { NSPoint(x: x, y: flipped ? top : bounds.height - top) }

        if let stamp = stampColor {
            let body = rect(3, 3, bounds.width - 6, bounds.height - 8)
            let tilt: CGFloat = role == "fechar" ? 3 : -3
            NSGraphicsContext.saveGraphicsState()
            let turn = NSAffineTransform()
            turn.translateX(by: body.midX, yBy: body.midY)
            turn.rotate(byDegrees: flipped ? tilt : -tilt)
            turn.translateX(by: -body.midX, yBy: -body.midY)
            turn.concat()
            if !fingerDown {
                Palco.tinta.setFill()
                NSBezierPath(roundedRect: body.offsetBy(dx: 2, dy: flipped ? 2 : -2), xRadius: 6, yRadius: 6).fill()
            }
            stamp.setFill()
            NSBezierPath(roundedRect: fingerDown ? body.offsetBy(dx: 1, dy: flipped ? 2 : -2) : body, xRadius: 6, yRadius: 6).fill()
            NSGraphicsContext.restoreGraphicsState()
            return
        }

        if highlight > 0 {
            let x0: CGFloat = 5, w = bounds.width - 10, top: CGFloat = 4, h = bounds.height - 8
            let shape = NSBezierPath()
            shape.move(to: point(x0, top + 0.13 * h))
            shape.line(to: point(x0 + w, top))
            shape.line(to: point(x0 + 0.985 * w, top + 0.86 * h))
            shape.line(to: point(x0 + 0.01 * w, top + h))
            shape.close()
            NSGraphicsContext.saveGraphicsState()
            let shown = highlightLeaving ? rect(x0 + (1 - highlight) * w, 0, highlight * w + 1, bounds.height) : rect(x0 - 1, 0, highlight * w + 1, bounds.height)
            shown.clip()
            Palco.amarelo.setFill()
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()
        }

        if let level = level, !fingerDown {
            let value = min(1, max(0, level()))
            let line = rect(bounds.midX - 13, bounds.height - 4 - 2.5, 26, 2.5)
            Palco.tinta.withAlphaComponent(0.2).setFill()
            NSBezierPath(roundedRect: line, xRadius: 1.25, yRadius: 1.25).fill()
            guard value > 0 else { return }
            Palco.tinta.setFill()
            NSBezierPath(roundedRect: NSRect(x: line.minX, y: line.minY, width: max(2.5, line.width * value), height: line.height), xRadius: 1.25, yRadius: 1.25).fill()
        }
    }

    /// The title as drawn: `attributedTitle` with `textColor` over it. In the palco theme, in the landing's
    /// Bricolage (800, 18 pt, tight), like the "esc" of the atelier.
    var styledTitle: NSAttributedString {
        let base = attributedTitle.touchBarTruncatingTitle
        if TouchBarMotion.palco, base.length > 0 {
            let styled = NSMutableAttributedString(attributedString: base)
            let all = NSRange(location: 0, length: styled.length)
            styled.addAttributes([
                .font: Palco.bricolage(18),
                .kern: -0.055 * 18,
                .baselineOffset: 1,
                .foregroundColor: palcoIconColor ?? textColor ?? Palco.tinta,
            ], range: all)
            IconLibrary.repaintInlineIcons(in: styled, color: palcoIconColor ?? iconColor ?? textColor ?? Palco.tinta)
            return styled
        }
        // A theme with a font sets it on every title, keeping the size the title already has.
        let themeFont = Theme.current.font
        let inlineIcons = base.length > 0 && base.attribute(IconLibrary.inlineIconKey, at: 0, effectiveRange: nil) != nil
        guard textColor != nil || themeFont != nil || inlineIcons, base.length > 0 else { return base }
        let recolored = NSMutableAttributedString(attributedString: base)
        let all = NSRange(location: 0, length: recolored.length)
        if let color = textColor { recolored.addAttribute(.foregroundColor, value: color, range: all) }
        if inlineIcons, let color = iconColor ?? textColor { IconLibrary.repaintInlineIcons(in: recolored, color: color) }
        if themeFont != nil {
            let size = (base.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)?.pointSize ?? 15
            if let font = ThemeFont.font(themeFont, size: size, weight: Theme.current.fontWeight) {
                recolored.addAttribute(.font, value: font, range: all)
            }
        }
        return recolored
    }

    var title: String {
        get {
            return attributedTitle.string
        }
        set {
            attributedTitle = newValue.defaultTouchbarAttributedString
        }
    }

    /// The hourglass set by `showLoadingPlaceholder()`; removed again by the first non-empty title.
    private var loadingImage: NSImage?

    var attributedTitle: NSAttributedString {
        didSet {
            // Only drop the image if it is still the placeholder: widgets such as CPU replace it with their
            // own icon before their first value arrives.
            if let placeholder = loadingImage, attributedTitle.length > 0 {
                loadingImage = nil
                if image === placeholder { image = nil }
            }
            button?.imagePosition = attributedTitle.length > 0 ? .imageLeading : .imageOnly
            button?.attributedTitle = styledTitle
            if previewChanges.observer != nil, !oldValue.isEqual(to: attributedTitle) { previewChanges.send() }
        }
    }

    var image: NSImage? {
        didSet {
            // Borderless (.inline) buttons draw template images grey and bordered ones white, and
            // contentTintColor does not change that on the Touch Bar (checked on an M1). Pre-tinting keeps
            // the outline icons white everywhere, e.g. on the borderless DnD / Dark Mode / Night Shift items.
            applyImage()
            previewChanges.send()
        }
    }

    private func applyImage() {
        let color = palcoIconColor ?? iconColor ?? .white
        button.image = image.map { $0.isTemplate ? IconLibrary.tinted($0, color: color) : $0 }
    }

    /// Elástica theme: while the finger is on a ring (a button drawn with a layer outline), the ring fills with
    /// its outline colour and the icon and title take the bar colour. Released, the fill fades out.
    func setPressedFill(_ pressed: Bool) {
        if material != nil {
            materialPressed = pressed
            button.needsDisplay = true
            return
        }
        if TouchBarMotion.palco {
            fingerDown = pressed
            if stampColor == nil, role != "simbolo" {
                if pressed { moveHighlight(in: true) } else if !highlightOn { moveHighlight(in: false) }
            }
            applyImage()
            button.attributedTitle = styledTitle
            button.needsDisplay = true
            return
        }
        guard usesLayerStyle, borderColor != nil, let layer = button.layer else { return }
        let target = pressed ? borderColor?.cgColor : backgroundColor?.cgColor
        let fade = CABasicAnimation(keyPath: "backgroundColor")
        fade.fromValue = layer.presentation()?.backgroundColor ?? layer.backgroundColor
        fade.toValue = target
        fade.duration = pressed ? 0.04 : 0.28
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.backgroundColor = target
        CATransaction.commit()
        layer.add(fade, forKey: "mtmr.pressFill")

        let tint = TouchBarMotion.pressedTint
        if pressed {
            button.image = image.map { $0.isTemplate ? IconLibrary.tinted($0, color: tint) : $0 }
            if attributedTitle.length > 0 {
                let title = NSMutableAttributedString(attributedString: styledTitle)
                title.addAttribute(.foregroundColor, value: tint, range: NSRange(location: 0, length: title.length))
                button.attributedTitle = title
            }
        } else {
            applyImage()
            button.attributedTitle = styledTitle
        }
    }

    private func reinstallButton() {
        let title = button.attributedTitle
        let image = button.image
        installCell(on: button)
        button.attributedTitle = title
        button.imagePosition = title.length > 0 ? .imageLeading : .imageOnly
        button.image = image
        view = button
        view.addGestureRecognizer(longClick)
        view.addGestureRecognizer(multiClick)
        finishViewConfiguration()
        effectOverlay?.rebuildEffect()
    }

    func applyAppearance(to mirror: NSButton) {
        mirror.appearance = button.window == nil ? TouchBarMetrics.appearance : button.effectiveAppearance
        // A material turns the bezel off (applyLayerStyle), so the mirror matches that, not the item's keys.
        let bezel = material == nil ? backgroundColor : nil
        let bordered = material == nil && (backgroundColor != nil || isBordered)
        if !(mirror.cell is CustomButtonCell) || mirror.bezelColor != bezel || mirror.isBordered != bordered {
            installCell(on: mirror)
        }
        if mirror.controlSize != button.controlSize { mirror.controlSize = button.controlSize }
        if mirror.font != button.font { mirror.font = button.font }
        mirror.attributedTitle = button.attributedTitle
        applyLayerStyle(on: mirror)
        mirror.imagePosition = button.imagePosition
        mirror.image = button.image
    }

    private func installCell(on button: NSButton) {
        let cell = CustomButtonCell(parentItem: self)
        button.cell = cell
        cell.lineBreakMode = .byTruncatingTail
        if let color = backgroundColor {
            cell.isBordered = true
            button.bezelColor = color
            button.bezelStyle = .rounded
            cell.backgroundColor = color
        } else {
            button.bezelColor = nil
            cell.backgroundColor = nil
            button.isBordered = isBordered
            button.bezelStyle = isBordered ? .rounded : .inline
        }
        button.imageScaling = .scaleNone
        button.imageHugsTitle = true
        button.contentTintColor = .white
        applyLayerStyle(on: button)
    }

    /// Draws background, outline and corners with the button's layer (see `borderColor`). A material draws in
    /// `CustomHeightButton.draw(_:)` instead, with the bezel off and the layer left plain (no clipping, so its
    /// shadow shows).
    private func applyLayerStyle(on button: NSButton) {
        if let m = material, !TouchBarMotion.palco {
            (button as? CustomHeightButton)?.horizontalPadding = 24 + 2 * m.sideInset
            button.isBordered = false
            button.bezelStyle = .inline
            button.bezelColor = nil
            (button.cell as? NSButtonCell)?.backgroundColor = nil
            button.wantsLayer = true
            if let layer = button.layer {
                layer.backgroundColor = nil
                layer.borderWidth = 0
                layer.cornerRadius = 0
                layer.masksToBounds = false
            }
            button.needsDisplay = true
            return
        }
        (button as? CustomHeightButton)?.horizontalPadding = usesLayerStyle ? 24 : 0
        guard usesLayerStyle else {
            if button.layer?.borderWidth ?? 0 > 0 || button.layer?.cornerRadius ?? 0 > 0 {
                button.layer?.backgroundColor = nil
                button.layer?.borderWidth = 0
                button.layer?.cornerRadius = 0
            }
            return
        }
        button.isBordered = false
        button.bezelStyle = .inline
        button.bezelColor = nil
        (button.cell as? NSButtonCell)?.backgroundColor = nil
        button.wantsLayer = true
        guard let layer = button.layer else { return }
        layer.backgroundColor = backgroundColor?.cgColor
        layer.cornerRadius = cornerRadius ?? 8
        layer.borderWidth = borderWidth ?? (borderColor == nil ? 0 : 2)
        layer.borderColor = borderColor?.cgColor
        layer.masksToBounds = true
    }

    func gestureRecognizer(_ gestureRecognizer: NSGestureRecognizer, shouldRequireFailureOf otherGestureRecognizer: NSGestureRecognizer) -> Bool {
        if gestureRecognizer == multiClick && otherGestureRecognizer == longClick
            || gestureRecognizer == longClick && otherGestureRecognizer == multiClick // need it
        {
            return false
        }
        return true
    }
    
    func callActions(for trigger: Action.Trigger) {
        let itemActions = self.actions.filter { $0.trigger == trigger }
        if itemActions.isEmpty, trigger == .singleTap { defaultTap?() }
        for itemAction in itemActions {
            itemAction.closure?()
        }
    }
    
    @objc func handleGestureSingleTap() {
        callActions(for: .singleTap)
    }
    
    @objc func handleGestureDoubleTap() {
        callActions(for: .doubleTap)
    }
    
    @objc func handleGestureTripleTap() {
        callActions(for: .tripleTap)
    }

    @objc func handleGestureLong(gr: NSPressGestureRecognizer) {
        switch gr.state {
        case .possible: // tiny hack because we're calling action manually
            callActions(for: .longTap)
            break
        default:
            break
        }
    }
}

class CustomHeightButton: NSButton {
    /// The effect riding on this button; while it lights the fill or the text, it also shows the glyphs.
    weak var effectOverlay: ButtonEffectOverlay?

    private var parentItem: CustomButtonTouchBarItem? { (cell as? CustomButtonCell)?.parentItem }

    /// Palco and materials draw through draw(_:) so the stamp, the highlight, the level line or the body go
    /// under the icon; an effect on the fill or the text takes the glyphs from there.
    override var wantsUpdateLayer: Bool {
        TouchBarMotion.palco || parentItem?.material != nil || effectOverlay?.drawsGlyph == true ? false : super.wantsUpdateLayer
    }

    override func draw(_ dirtyRect: NSRect) {
        let item = parentItem
        if TouchBarMotion.palco, let item = item {
            item.drawPalcoDecorations(in: bounds, flipped: isFlipped)
        } else if let item = item, let material = item.material {
            MaterialRenderer.draw(material, in: bounds, flipped: isFlipped, pressed: item.materialPressed)
        }
        if let overlay = effectOverlay, overlay.drawsGlyph {
            overlay.setGlyph(renderGlyphs())
            return
        }
        super.draw(dirtyRect)
    }

    /// The title and the image as the cell draws them (no bezel), into an image the size of the button.
    private func renderGlyphs() -> CGImage? {
        guard let cell = cell, bounds.width >= 1, bounds.height >= 1 else { return nil }
        let scale = max(2, window?.backingScaleFactor ?? 2)
        let width = Int((bounds.width * scale).rounded(.up)), height = Int((bounds.height * scale).rounded(.up))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // No font smoothing: on a transparent bitmap it thickens the strokes and the text looked bold next to the
        // same text drawn by the button itself.
        ctx.setAllowsFontSmoothing(false)
        ctx.setShouldSmoothFonts(false)
        ctx.scaleBy(x: scale, y: scale)
        if isFlipped {
            ctx.translateBy(x: 0, y: bounds.height)
            ctx.scaleBy(x: 1, y: -1)
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: isFlipped)
        cell.drawInterior(withFrame: bounds, in: self)
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()
    }

    /// Extra width for buttons drawn with a layer: without the system bezel they lose its side margins.
    var horizontalPadding: CGFloat = 0 {
        didSet { if oldValue != horizontalPadding { invalidateIntrinsicContentSize() } }
    }

    override var intrinsicContentSize: NSSize {
        var size = super.intrinsicContentSize
        size.height = TouchBarMetrics.height
        if horizontalPadding > 0 { size.width = max(size.width + horizontalPadding, 44) }
        return size
    }
}

class CustomButtonCell: NSButtonCell {
    weak var parentItem: CustomButtonTouchBarItem?

    init(parentItem: CustomButtonTouchBarItem) {
        super.init(textCell: "")
        self.parentItem = parentItem
    }

    /// Palco: the icon of a button with a level line sits 2 pt higher, above the line.
    override func drawImage(_ image: NSImage, withFrame frame: NSRect, in controlView: NSView) {
        var frame = frame
        if TouchBarMotion.palco, parentItem?.level != nil { frame.origin.y += controlView.isFlipped ? -2 : 2 }
        super.drawImage(image, withFrame: frame, in: controlView)
    }

    override func highlight(_ flag: Bool, withFrame cellFrame: NSRect, in controlView: NSView) {
        if TouchBarMotion.palco { return } // the highlight and the jelly show the press
        super.highlight(flag, withFrame: cellFrame, in: controlView)
        if parentItem?.usesLayerStyle == true || parentItem?.material != nil { return } // the press animation (TouchBarMotion) shows it
        if !isBordered {
            if flag {
                setAttributedTitle(attributedTitle, withColor: .lightGray)
            } else if let parentItem = self.parentItem {
                attributedTitle = parentItem.styledTitle
            }
        }
    }
    
    required init(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setAttributedTitle(_ title: NSAttributedString, withColor color: NSColor) {
        let attrTitle = NSMutableAttributedString(attributedString: title)
        attrTitle.addAttributes([.foregroundColor: color], range: NSRange(location: 0, length: attrTitle.length))
        attributedTitle = attrTitle
    }
}

// Thanks to https://stackoverflow.com/a/49843893
final class MultiClickGestureRecognizer: NSClickGestureRecognizer {

    private let _action: Selector
    private let _doubleAction: Selector
    private let _tripleAction: Selector
    private var _clickCount: Int = 0
    
    public var isDoubleClickEnabled = true
    public var isTripleClickEnabled = true

    override var action: Selector? {
        get {
            return nil /// prevent base class from performing any actions
        } set {
            if newValue != nil { // if they are trying to assign an actual action
                fatalError("Only use init(target:action:doubleAction) for assigning actions")
            }
        }
    }

    required init(target: AnyObject, action: Selector, doubleAction: Selector, tripleAction: Selector) {
        _action = action
        _doubleAction = doubleAction
        _tripleAction = tripleAction
        super.init(target: target, action: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(target:action:doubleAction:tripleAction) is only support atm")
    }
    
    override func touchesBegan(with event: NSEvent) {
        HapticFeedback.instance.tap(type: .click)
        if let view = view {
            TouchBarMotion.press(view, down: true)
            let finger = event.touches(matching: .began, in: view).first?.location(in: view)
            EffectRegistry.touched(view, at: finger ?? NSPoint(x: view.bounds.midX, y: view.bounds.midY))
        }
        super.touchesBegan(with: event)
    }

    override func touchesCancelled(with event: NSEvent) {
        if let view = view { TouchBarMotion.press(view, down: false) }
        super.touchesCancelled(with: event)
    }

    override func touchesEnded(with event: NSEvent) {
        HapticFeedback.instance.tap(type: .back)
        if let view = view { TouchBarMotion.press(view, down: false) }
        super.touchesEnded(with: event)
        countTap()
    }

    /// One more tap: acts at once when the item has no double or triple tap, otherwise waits to see how many
    /// follow.
    private func countTap() {
        _clickCount += 1

        var delayThreshold: TimeInterval // fine tune this as needed

        guard isDoubleClickEnabled || isTripleClickEnabled else {
            _ = target?.perform(_action)
            return
        }
        
        if (isTripleClickEnabled) {
            delayThreshold = 0.4
            perform(#selector(_resetAndPerformActionIfNecessary), with: nil, afterDelay: delayThreshold)
            if _clickCount == 3 {
                _ = target?.perform(_tripleAction)
            }
        } else {
            delayThreshold = 0.3
            perform(#selector(_resetAndPerformActionIfNecessary), with: nil, afterDelay: delayThreshold)
            if _clickCount == 2 {
                _ = target?.perform(_doubleAction)
            }
        }
    }

    @objc private func _resetAndPerformActionIfNecessary() {
        if _clickCount == 1 {
            _ = target?.perform(_action)
        }
        if isTripleClickEnabled && _clickCount == 2 {
            _ = target?.perform(_doubleAction)
        }
        _clickCount = 0
    }
}

/// The bar on screen: a click is a tap, a double click a double tap (the same counting), without haptics.
extension MultiClickGestureRecognizer: PointerTouchRecognizer {
    func pointerBegan(at point: NSPoint) {
        if let view = view {
            TouchBarMotion.press(view, down: true)
            EffectRegistry.touched(view, at: point)
        }
    }

    func pointerEnded(at _: NSPoint, cancelled: Bool) {
        if let view = view { TouchBarMotion.press(view, down: false) }
        if !cancelled { countTap() }
    }
}

class LongPressGestureRecognizer: NSPressGestureRecognizer, PointerTouchRecognizer {
    var recognizeTimeout = 0.4
    private var timer: Timer?
    /// The bar on screen: where the mouse went down, and whether holding it already fired.
    private var pointerStart: NSPoint?
    private(set) var pointerAnswered = false

    override func touchesBegan(with event: NSEvent) {
        timerInvalidate()
        
        let touches = event.touches(for: self.view!)
        if touches.count == 1 { // to prevent it for built-in two/three-finger gestures
            timer = Timer.scheduledTimer(timeInterval: recognizeTimeout, target: self, selector: #selector(self.onTimer), userInfo: nil, repeats: false)
        }
        
        super.touchesBegan(with: event)
    }
    
    override func touchesMoved(with event: NSEvent) {
        timerInvalidate() // to prevent it for built-in two/three-finger gestures
        super.touchesMoved(with: event)
    }
    
    override func touchesCancelled(with event: NSEvent) {
        timerInvalidate()
        super.touchesCancelled(with: event)
    }
    
    override func touchesEnded(with event: NSEvent) {
        timerInvalidate()
        super.touchesEnded(with: event)
    }
    
    private func timerInvalidate() {
        if let timer = timer {
            timer.invalidate()
            self.timer = nil
        }
    }
    
    @objc private func onTimer() {
        if let target = self.target, let action = self.action {
            if pointerStart != nil { pointerAnswered = true }
            target.performSelector(onMainThread: action, with: self, waitUntilDone: false)
            HapticFeedback.instance.tap(type: .strong)
        }
    }

    // MARK: The bar on screen: holding the mouse button is a long press

    func pointerBegan(at point: NSPoint) {
        timerInvalidate()
        pointerStart = point
        pointerAnswered = false
        timer = Timer.scheduledTimer(timeInterval: recognizeTimeout, target: self, selector: #selector(self.onTimer), userInfo: nil, repeats: false)
    }

    func pointerMoved(at point: NSPoint) {
        // A hand on a mouse is never perfectly still: only a real move cancels, as a finger's slide does.
        guard let start = pointerStart, hypot(point.x - start.x, point.y - start.y) > 6 else { return }
        timerInvalidate()
    }

    func pointerEnded(at _: NSPoint, cancelled _: Bool) {
        timerInvalidate()
        pointerStart = nil
    }
    
    deinit {
        timerInvalidate()
    }
}

extension IconLibrary {
    // Lives here, not in IconLibrary.swift, because it needs `defaultTouchbarAttributedString` and the
    // unit-test target compiles IconLibrary.swift without this file.
    /// Marks an inline icon with its name, so a button can paint it in its own icon colour later.
    static let inlineIconKey = NSAttributedString.Key("io.github.jotage0410.toque.inlineIcon")

    /// The colour inline icons get when nothing else says: the theme's icon (or text) colour, else white.
    static var defaultInlineColor: NSColor { Theme.current.iconColor ?? Theme.current.textColor ?? .white }

    /// Icon followed by `text` in the standard Touch Bar text style; `fallbackText` stands in for the icon
    /// while its asset is missing (the previous emoji). The icon takes the theme's colour; a button repaints
    /// it in its own (`CustomButtonTouchBarItem.styledTitle`).
    static func title(icon name: String, fallbackText: String, text: String = "", color: NSColor? = nil) -> NSAttributedString {
        let styled = (fallbackText + text).defaultTouchbarAttributedString
        let attributes = styled.attributes(at: 0, effectiveRange: nil)
        guard let font = attributes[.font] as? NSFont,
            let inline = inlineIcon(name, color: color ?? defaultInlineColor, font: font) else { return styled }
        let result = NSMutableAttributedString(attributedString: inline)
        result.addAttributes(attributes, range: NSRange(location: 0, length: result.length))
        result.addAttribute(inlineIconKey, value: name, range: NSRange(location: 0, length: result.length))
        result.append(NSAttributedString(string: text, attributes: attributes))
        result.setAlignment(.center, range: NSRange(location: 0, length: result.length))
        return result
    }

    /// Paints the inline icons of a title (those made by `title(icon:)`) in `color`.
    static func repaintInlineIcons(in title: NSMutableAttributedString, color: NSColor) {
        title.enumerateAttribute(inlineIconKey, in: NSRange(location: 0, length: title.length)) { value, range, _ in
            guard let name = value as? String, let image = image(named: name),
                  let attachment = title.attribute(.attachment, at: range.location, effectiveRange: nil) as? NSTextAttachment else { return }
            let bounds = attachment.bounds
            let repainted = NSTextAttachment()
            repainted.image = tinted(image, color: color)
            repainted.bounds = bounds
            title.addAttribute(.attachment, value: repainted, range: range)
        }
    }
}

extension CustomButtonTouchBarItem {
    /// The "loading" hourglass shown until an item has its first value: the hourglass icon, or the
    /// "⏳" emoji passed to `init` while that icon asset is missing.
    func showLoadingPlaceholder() {
        // As the button image rather than an inline attachment: alone in a title the attachment sat low and
        // small (it is aligned to the text baseline), while button images are centred like every other icon.
        // Items that already show their own icon (CPU) get the hourglass inline next to it instead.
        guard image == nil, let hourglass = IconLibrary.image(named: "hourglass") else {
            attributedTitle = IconLibrary.title(icon: "hourglass", fallbackText: "⏳")
            return
        }
        attributedTitle = NSAttributedString(string: "")
        image = hourglass
        loadingImage = hourglass
    }
}

extension String {
    var defaultTouchbarAttributedString: NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingTail
        return NSAttributedString(string: self, attributes: [.foregroundColor: NSColor.white,
            .font: NSFont.systemFont(ofSize: 15), .baselineOffset: 1, .paragraphStyle: paragraph])
    }
}

extension NSAttributedString {
    /// Script output can supply its own paragraph styles, fonts, colors and explicit newlines.
    var touchBarTruncatingTitle: NSAttributedString {
        var result: NSMutableAttributedString?
        enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: length)) { value, range, _ in
            let style = value as? NSParagraphStyle ?? .default
            guard style.lineBreakMode != .byTruncatingTail else { return }
            let paragraph = style.mutableCopy() as! NSMutableParagraphStyle
            if value == nil { paragraph.alignment = .center }
            paragraph.lineBreakMode = .byTruncatingTail
            if result == nil { result = NSMutableAttributedString(attributedString: self) }
            result?.addAttribute(.paragraphStyle, value: paragraph, range: range)
        }
        return result ?? self
    }
}
