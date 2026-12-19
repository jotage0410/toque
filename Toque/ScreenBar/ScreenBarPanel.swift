// The window of the screen bar and the mouse as a finger.
//
// The panel never becomes key or main and never activates Toque, so keys, shortcuts and Ask Claude still go
// to the app in front. It sits at the status bar level (above windows and the Dock, below menus), on every
// space and over full-screen apps.
//
// Toque's buttons have no target or action: they act in their gesture recognizers, which only read touches.
// The panel takes the mouse first and drives those recognizers through `PointerTouchRecognizer`, the same
// code a finger runs (press animation, ripple, double, triple and long press, the cord, closing a group by
// tapping beside it). Sliders and system buttons get the mouse directly. Only this window does it, so on
// the Touch Bar one touch is still one action.

import AppKit

/// A recognizer that the mouse can drive on the screen bar, through the same code as a finger.
protocol PointerTouchRecognizer: NSGestureRecognizer {
    /// Whether a press at `point` (in the recognizer's view) belongs to this recognizer.
    func pointerAccepts(_ point: NSPoint) -> Bool
    func pointerBegan(at point: NSPoint)
    func pointerMoved(at point: NSPoint)
    /// `cancelled`: let go outside the item, or another recognizer of the press already answered.
    func pointerEnded(at point: NSPoint, cancelled: Bool)
    /// True once this press has done its thing before the button was let go (a long press).
    var pointerAnswered: Bool { get }
}

extension PointerTouchRecognizer {
    func pointerAccepts(_ point: NSPoint) -> Bool { true }
    func pointerMoved(at point: NSPoint) {}
    var pointerAnswered: Bool { false }
}

final class ScreenBarPanel: NSPanel {
    let barView = ScreenBarView(frame: NSRect(origin: .zero, size: ScreenBarPlacement.logicalSize))

    init() {
        super.init(contentRect: NSRect(origin: .zero, size: ScreenBarPlacement.logicalSize),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .utilityWindow
        isReleasedWhenClosed = false
        appearance = TouchBarMetrics.appearance
        contentView = barView
        setAccessibilityLabel("Toque")
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown where event.modifierFlags.contains(.control), .rightMouseDown:
            barView.showMenu(for: event)
            return
        case .leftMouseDown:
            if barView.pointerDown(event) { return }
        case .leftMouseDragged:
            if barView.pointerDragged(event) { return }
        case .leftMouseUp:
            if barView.pointerUp(event) { return }
        case .scrollWheel:
            if barView.scrollSideways(event) { return }
        default:
            break
        }
        super.sendEvent(event)
    }
}

/// The housing (the theme's bar colour, or the black of the OLED, with rounded corners and a hairline rim)
/// and the bar inside it, drawn in Touch Bar points and scaled to the panel: frame in screen points, bounds
/// in Touch Bar points, so nothing is laid out again at another size and clicks land where they should.
final class ScreenBarView: NSView {
    private let stage = NSView()
    private let clip = NSView()
    private weak var hosted: NSView?
    private var active: [PointerTouchRecognizer] = []
    private var tracking: NSTrackingArea?
    /// The pointer went onto or off the bar (auto-hide).
    var onPointerInside: ((Bool) -> Void)?

    var scale: CGFloat = 1 {
        didSet { if oldValue != scale { arrange() } }
    }

    private var housingColor: NSColor = .black {
        didSet { applyHousing() }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = true
        autoresizingMask = [.width, .height]
        stage.wantsLayer = true
        clip.wantsLayer = true
        clip.layer?.masksToBounds = true
        clip.layer?.cornerRadius = 5
        stage.addSubview(clip)
        addSubview(stage)
        arrange()
        applyHousing()
    }

    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        arrange()
    }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }

    private func arrange() {
        let logical = ScreenBarPlacement.logicalSize
        stage.frame = bounds
        stage.bounds = NSRect(origin: .zero, size: logical)
        let m = ScreenBarPlacement.margin
        clip.frame = NSRect(x: m, y: m, width: logical.width - 2 * m, height: logical.height - 2 * m)
        let s = bounds.width / max(1, logical.width)
        layer?.cornerRadius = 8 * s
        layer?.borderWidth = 1
    }

    private func applyHousing() {
        layer?.backgroundColor = housingColor.cgColor
        let light = (housingColor.usingColorSpace(.sRGB)?.brightnessComponent ?? 0) > 0.6
        layer?.borderColor = (light ? NSColor.black.withAlphaComponent(0.14) : NSColor.white.withAlphaComponent(0.12)).cgColor
    }

    /// Puts `root` (the main bar or an open group) in the housing, in place of what was there.
    func host(_ root: NSView?, housing: NSColor?) {
        housingColor = housing ?? .black
        guard hosted !== root else { return }
        active.removeAll()
        if let old = hosted, old.superview === clip { old.removeFromSuperview() }
        hosted = root
        guard let root = root else { return }
        root.removeFromSuperview()
        clip.addSubview(root)
        // Pinned with constraints: a bar item's view comes with its own (and translatesAutoresizingMask off), so
        // a frame alone would leave it at its fitting width. Inside the clip everything is in Touch Bar points.
        root.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: clip.trailingAnchor),
            root.topAnchor.constraint(equalTo: clip.topAnchor),
            root.bottomAnchor.constraint(equalTo: clip.bottomAnchor),
        ])
        // The Touch Bar stretches the middle (the scroller, the cord, the Palco) between the left and the right
        // items; a stack in a window leaves the extra room after the left ones unless it is told to fill.
        if let stack = root as? NSStackView {
            stack.distribution = .fill
            for view in stack.arrangedSubviews where view is NSScrollView {
                view.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
            }
        }
        root.needsLayout = true
    }

    // MARK: Auto-hide

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking = tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with _: NSEvent) { onPointerInside?(true) }
    override func mouseExited(with _: NSEvent) { onPointerInside?(false) }

    // MARK: The mouse as a finger

    private func hitView(_ event: NSEvent) -> NSView? {
        let point = superview?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow
        return hitTest(point)
    }

    private static func pointerRecognizers(of view: NSView) -> [PointerTouchRecognizer] {
        view.gestureRecognizers.compactMap { $0 as? PointerTouchRecognizer }.filter(\.isEnabled)
    }

    /// The deepest item under the pointer that knows the mouse: its recognizers start, a control tracks the
    /// mouse itself. Returns false when nothing took the press (the window handles it as usual).
    func pointerDown(_ event: NSEvent) -> Bool {
        active.removeAll()
        var view = hitView(event)
        while let current = view, current !== self {
            let point = current.convert(event.locationInWindow, from: nil)
            let recognizers = Self.pointerRecognizers(of: current).filter { $0.pointerAccepts(point) }
            if !recognizers.isEmpty {
                active = recognizers
                recognizers.forEach { $0.pointerBegan(at: point) }
                return true
            }
            if let control = current as? NSControl, control.isEnabled {
                // Sliders and system buttons track the mouse themselves; called directly because the panel is
                // never key, which would make AppKit swallow the first click.
                control.mouseDown(with: event)
                return true
            }
            view = current.superview
        }
        return false
    }

    func pointerDragged(_ event: NSEvent) -> Bool {
        guard !active.isEmpty else { return false }
        for recognizer in active {
            guard let view = recognizer.view else { continue }
            recognizer.pointerMoved(at: view.convert(event.locationInWindow, from: nil))
        }
        return true
    }

    func pointerUp(_ event: NSEvent) -> Bool {
        guard !active.isEmpty else { return false }
        let recognizers = active
        active.removeAll()
        let answered = recognizers.contains { $0.pointerAnswered }
        for recognizer in recognizers {
            guard let view = recognizer.view else { continue }
            let point = view.convert(event.locationInWindow, from: nil)
            let outside = !view.bounds.contains(point)
            recognizer.pointerEnded(at: point, cancelled: outside || (answered && !recognizer.pointerAnswered))
        }
        return true
    }

    /// A mouse wheel turns vertically; the bar scrolls sideways.
    func scrollSideways(_ event: NSEvent) -> Bool {
        guard abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) else { return false }
        var view = hitView(event)
        while let current = view, current !== self {
            if let scroll = current as? NSScrollView, let document = scroll.documentView {
                let clipView = scroll.contentView
                let room = document.frame.width - clipView.bounds.width
                guard room > 0 else { return false }
                let step = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 10
                var origin = clipView.bounds.origin
                origin.x = min(room, max(0, origin.x - step))
                clipView.scroll(to: origin)
                scroll.reflectScrolledClipView(clipView)
                return true
            }
            view = current.superview
        }
        return false
    }

    /// Right click (or Control-click): the bar's own menu, never an item's action.
    func showMenu(for event: NSEvent) {
        guard let menu = (NSApp.delegate as? AppDelegate)?.screenBarContextMenu() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}

/// The thin strip at the screen edge that brings an automatically hidden bar back.
final class ScreenBarRevealPanel: NSPanel {
    var onEnter: (() -> Void)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 100, height: 2),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        // Not fully clear: the window server lets the pointer through pixels that are.
        backgroundColor = NSColor(white: 0, alpha: 0.004)
        ignoresMouseEvents = false
        hasShadow = false
        isReleasedWhenClosed = false
        let edge = RevealEdgeView(frame: NSRect(x: 0, y: 0, width: 100, height: 2))
        edge.autoresizingMask = [.width, .height]
        edge.onEnter = { [weak self] in self?.onEnter?() }
        contentView = edge
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class RevealEdgeView: NSView {
    var onEnter: (() -> Void)?
    private var tracking: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking = tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with _: NSEvent) { onEnter?() }
}
