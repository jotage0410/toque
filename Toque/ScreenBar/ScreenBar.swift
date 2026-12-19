// The bar on screen: Toque's own bar in a floating panel above the Dock, for Macs without a Touch Bar and
// for anyone who wants it on screen.
//
// The panel hosts the very views the Touch Bar would show (not copies), so themes, Elástica, the Palco and
// live widgets are the real thing, and a click is a touch (ScreenBarPanel routes it to the item's own
// recognizers). A view has one parent, so there is one output at a time: while the bar is on screen, the
// Touch Bar goes back to Apple's own bar.

import AppKit

/// Where the bar goes.
enum BarOutput {
    case touchBar, screen, none

    static var current: BarOutput {
        if ScreenBarSettings.isOn { return .screen }
        return TouchBarHardware.isPresent ? .touchBar : .none
    }
}

enum TouchBarHardware {
    /// `-ToqueSimulateNoTouchBar YES`: act like a Mac without a Touch Bar, next to the installed app. The Touch
    /// Bar, the Control Strip, the `toque` command, the welcome window, the permission prompt and the saved
    /// settings are left alone, so a build can be tried on a Mac that has a Touch Bar.
    static let simulatesNone = UserDefaults.standard.bool(forKey: "ToqueSimulateNoTouchBar")

    /// Read once: the Touch Bar does not come and go.
    static let isPresent: Bool = !simulatesNone && MTMRMainTouchBarSize().width > 0
}

enum ScreenBarPosition: String, CaseIterable {
    case bottom, top
}

/// The screen bar's settings, in user defaults (in memory only under `-ToqueSimulateNoTouchBar`).
enum ScreenBarSettings {
    static let sizes: [CGFloat] = [0.85, 1, 1.25, 1.5]
    private static let prefix = "io.github.jotage0410.toque.screenBar."
    private static var memory: [String: Any] = [:]

    private static func value(_ key: String) -> Any? {
        TouchBarHardware.simulatesNone ? memory[key] : UserDefaults.standard.object(forKey: prefix + key)
    }

    private static func store(_ value: Any, _ key: String) {
        if TouchBarHardware.simulatesNone {
            memory[key] = value
        } else {
            UserDefaults.standard.set(value, forKey: prefix + key)
        }
    }

    /// Shown on screen. Until the user chooses, on when the Mac has no Touch Bar.
    static var isOn: Bool {
        get { value("shown") as? Bool ?? !TouchBarHardware.isPresent }
        set { store(newValue, "shown") }
    }

    /// 0.85, 1, 1.25 or 1.5; 1 = one Touch Bar point per screen point.
    static var scale: CGFloat {
        get {
            let stored = CGFloat(value("scale") as? Double ?? 1)
            return sizes.min { abs($0 - stored) < abs($1 - stored) } ?? 1
        }
        set { store(Double(newValue), "scale") }
    }

    static var position: ScreenBarPosition {
        get { (value("position") as? String).flatMap(ScreenBarPosition.init(rawValue:)) ?? .bottom }
        set { store(newValue.rawValue, "position") }
    }

    /// Off by default: the bar stays until it is hidden. On: it slides away and comes back at the screen edge.
    static var hidesAutomatically: Bool {
        get { value("autoHide") as? Bool ?? false }
        set { store(newValue, "autoHide") }
    }
}

/// Where the panel goes on a screen. Pure, so it can be tested without screens.
struct ScreenBarPlacement {
    /// Space between the bar and the Dock (or the screen edge, or the menu bar).
    static let gap: CGFloat = 8
    /// The housing around the 30 pt bar, in Touch Bar points.
    static let margin: CGFloat = 3
    /// The housing at 100%: the area of a 13-inch MacBook Pro bar with a physical Esc key, so a bar made on
    /// screen fits the real one.
    static let logicalSize = NSSize(width: TouchBarGeometry.physicalEscapePanel + 2 * margin,
                                    height: TouchBarMetrics.height + 2 * margin)

    let frame: NSRect
    /// The scale actually used: smaller than asked when the screen is too narrow.
    let scale: CGFloat
    /// The thin strip at the screen edge that brings an automatically hidden bar back.
    let revealStrip: NSRect

    /// `screen` is the screen's frame and `visible` its visible frame (without the Dock and the menu bar).
    init(screen: NSRect, visible: NSRect, scale requested: CGFloat, position: ScreenBarPosition) {
        let logical = Self.logicalSize
        let room = max(160, visible.width - 2 * Self.gap)
        let scale = max(0.25, min(requested, room / logical.width))
        let size = NSSize(width: (logical.width * scale).rounded(), height: (logical.height * scale).rounded())
        let x = (visible.midX - size.width / 2).rounded()
        let y: CGFloat
        switch position {
        case .bottom: y = visible.minY + Self.gap
        case .top: y = visible.maxY - Self.gap - size.height
        }
        frame = NSRect(x: x, y: y.rounded(), width: size.width, height: size.height)
        self.scale = scale
        let strip: CGFloat = 2
        switch position {
        case .bottom: revealStrip = NSRect(x: x, y: screen.minY, width: size.width, height: strip)
        case .top: revealStrip = NSRect(x: x, y: visible.maxY - strip, width: size.width, height: strip)
        }
    }
}

/// Shows, hides and places the panel. The Touch Bar controller hands it the root view to host.
final class ScreenBarController {
    static let shared = ScreenBarController()

    private var panel: ScreenBarPanel?
    private var revealPanel: ScreenBarRevealPanel?
    private var observers: [NSObjectProtocol] = []
    private var hideTimer: Timer?
    /// Presented by the Touch Bar controller (it may still be out of sight while hidden automatically).
    private(set) var isPresented = false

    /// On screen right now.
    var isVisible: Bool { panel?.isVisible == true }

    func show(root: NSView?) {
        let panel = self.panel ?? makePanel()
        panel.barView.host(root, housing: Theme.current.barBackground)
        isPresented = true
        startObserving()
        place()
        if ScreenBarSettings.hidesAutomatically {
            slideAway()
        } else {
            revealPanel?.orderOut(nil)
            panel.orderFrontRegardless()
        }
    }

    /// A group opened or closed: the same panel, other content.
    func setRoot(_ root: NSView?) {
        panel?.barView.host(root, housing: Theme.current.barBackground)
    }

    /// Dismissed by the bar (exit button, an app in the blocklist, nothing to show).
    func hide() {
        isPresented = false
        hideTimer?.invalidate()
        panel?.orderOut(nil)
        revealPanel?.orderOut(nil)
    }

    /// The bar went back to the Touch Bar: let go of the views and the panels.
    func tearDown() {
        hide()
        panel?.barView.host(nil, housing: nil)
        panel?.close()
        revealPanel?.close()
        panel = nil
        revealPanel = nil
        observers.forEach { NotificationCenter.default.removeObserver($0); NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers.removeAll()
    }

    /// Size, position or auto-hide changed.
    func settingsChanged() {
        guard isPresented, let panel = panel else { return }
        place()
        if ScreenBarSettings.hidesAutomatically {
            slideAway()
        } else {
            hideTimer?.invalidate()
            revealPanel?.orderOut(nil)
            panel.orderFrontRegardless()
        }
    }

    // MARK: Placement

    private func makePanel() -> ScreenBarPanel {
        let panel = ScreenBarPanel()
        panel.barView.onPointerInside = { [weak self] inside in self?.pointerInside(inside) }
        self.panel = panel
        return panel
    }

    /// The screen under the pointer.
    private var currentScreen: NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens.first
    }

    private var placement: ScreenBarPlacement? {
        guard let screen = currentScreen else { return nil }
        return ScreenBarPlacement(screen: screen.frame, visible: screen.visibleFrame,
                                  scale: ScreenBarSettings.scale, position: ScreenBarSettings.position)
    }

    private func place() {
        guard let panel = panel, let placement = placement else { return }
        if panel.frame != placement.frame { panel.setFrame(placement.frame, display: true) }
        panel.barView.scale = placement.scale
        revealPanel?.setFrame(placement.revealStrip, display: false)
    }

    /// Follows the pointer to another screen, and the Dock when it moves or changes size: checked when the
    /// screens change, the space changes or another app comes forward, never on a timer.
    private func startObserving() {
        guard observers.isEmpty else { return }
        let replace: (Notification) -> Void = { [weak self] _ in self?.place() }
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                                object: nil, queue: .main, using: replace))
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main, using: replace))
        observers.append(workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main, using: replace))
    }

    // MARK: Hiding automatically

    /// Out of sight, with a thin strip at the screen edge that brings it back.
    private func slideAway() {
        hideTimer?.invalidate()
        guard isPresented, let placement = placement else { return }
        panel?.orderOut(nil)
        let reveal = revealPanel ?? {
            let reveal = ScreenBarRevealPanel()
            reveal.onEnter = { [weak self] in self?.reveal() }
            revealPanel = reveal
            return reveal
        }()
        reveal.setFrame(placement.revealStrip, display: false)
        reveal.orderFrontRegardless()
    }

    private func reveal() {
        guard isPresented, let panel = panel else { return }
        place()
        revealPanel?.orderOut(nil)
        panel.orderFrontRegardless()
        // Passing by the edge without going onto the bar hides it again.
        scheduleHide(after: 1.2)
    }

    private func pointerInside(_ inside: Bool) {
        guard ScreenBarSettings.hidesAutomatically, isPresented else { return }
        if inside { hideTimer?.invalidate() } else { scheduleHide(after: 0.7) }
    }

    private func scheduleHide(after delay: TimeInterval) {
        hideTimer?.invalidate()
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self, let panel = self.panel else { return }
            // Still on the bar, or dragging a slider past its edge: not yet.
            if NSMouseInRect(NSEvent.mouseLocation, panel.frame, false) || NSEvent.pressedMouseButtons != 0 {
                self.scheduleHide(after: 0.7)
            } else {
                self.slideAway()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        hideTimer = timer
    }
}
