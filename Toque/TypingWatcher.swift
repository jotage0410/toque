//
//  TypingWatcher.swift
//  Toque
//
//  The stock Touch Bar changes while you write: word suggestions and an emoji button. Toque covers the whole
//  bar, so it has to decide what happens then (the "While typing" menu, `TypingMode`):
//  - bar: Toque stays and shows its own typing bar in the theme, with suggestions and emoji (TypingBarItems.swift);
//  - system: Toque steps aside (the bar shrinks to its Control Strip button) and Apple's suggestions show;
//  - keep: nothing changes.
//
//  Privacy: it reads where the focus is (Accessibility: the role of the focused element). The typing bar also
//  reads the few words before the caret to ask macOS for suggestions, in memory only; never a password field.
//  In "system" mode, without the Accessibility permission or in apps that keep their accessibility tree to
//  themselves, it goes by how often a key goes down, never which key.
//

import AppKit
import ApplicationServices
import os

private let log = Logger(subsystem: "io.github.jotage0410.Toque", category: "typing")

/// What the bar does while a text field of another app has the focus.
enum TypingMode: String, CaseIterable {
    /// Toque's own typing bar: suggestions and emoji in the theme.
    case bar
    /// Toque steps aside for Apple's suggestions.
    case system
    /// Toque's bar stays as it is.
    case keep

    /// The typing bar needs Accessibility to read the word and to type the suggestion; without it Apple's
    /// suggestions are the next best thing.
    func effective(trusted: Bool) -> TypingMode {
        self == .bar && !trusted ? .system : self
    }

    /// From the old switch: off kept the bar as it was; on, or never touched, gets the typing bar.
    static func migrated(stepAsideWhileTyping: Bool?) -> TypingMode {
        stepAsideWhileTyping == false ? .keep : .bar
    }
}

final class TypingWatcher {
    static let shared = TypingWatcher()

    /// Called on the main queue when `isTyping` or `textElement` changes.
    var onChange: (() -> Void)?

    /// True while a text field has the focus (and the person did not bring the bar back over it).
    var isTyping: Bool { typing && !heldBack }

    /// The focused text field, when the app says where the focus is (the typing bar reads the caret from it).
    private(set) var textElement: AXUIElement?

    /// The mode in force: the menu's choice, or Apple's suggestions while the typing bar has no permission.
    var mode: TypingMode { AppSettings.whileTyping.effective(trusted: AXIsProcessTrusted()) }

    /// Toque steps aside so Apple's suggestions show.
    var stepsAsideForTyping: Bool { !previewing && mode == .system && isTyping }

    /// Toque shows its typing bar: only when the focus is known to be in text, never from the keys alone.
    var showsTypingBar: Bool { previewing || (mode == .bar && isTyping && textElement != nil) }

    /// `toque://typing`: the typing bar for a few seconds with example words, without a text field, so a
    /// theme can be checked while typing (also without the Accessibility permission).
    private(set) var previewing = false
    private var previewEnd: DispatchWorkItem?

    func preview(seconds: Double) {
        previewEnd?.cancel()
        previewing = true
        onChange?()
        let end = DispatchWorkItem { [weak self] in
            self?.previewing = false
            self?.onChange?()
        }
        previewEnd = end
        DispatchQueue.main.asyncAfter(deadline: .now() + min(max(seconds, 1), 60), execute: end)
    }

    private var typing = false
    /// The user brought the bar back from the Control Strip while typing: it stays until the focus moves.
    private var heldBack = false
    private var observer: AXObserver?
    private var appElement: AXUIElement?
    private var observedPid: pid_t = 0
    private var pending: DispatchWorkItem?
    private var keyPoll: Timer?
    private var lastKeyCount: UInt32 = 0
    private var keyTimes: [CFTimeInterval] = []
    /// Apps asked once to build their accessibility tree (Electron), by process.
    private var askedForTree: Set<pid_t> = []
    /// Apps asked once as a screen reader would (Chrome), by process.
    private var askedAsScreenReader: Set<pid_t> = []

    private init() {}

    /// Whether the feature may run: a mode that does something, and a real Touch Bar.
    var isActive: Bool {
        mode != .keep && BarOutput.current == .touchBar
    }

    /// The front app changed: watch the new one and decide at once (no delay), before the bar is laid out,
    /// so switching to an app whose text field has the focus does not flash Toque's bar first.
    func frontmostChanged() {
        detach()
        pending?.cancel()
        pending = nil
        heldBack = false
        textElement = nil
        guard isActive, let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            typing = false
            return
        }
        guard AXIsProcessTrusted() else {
            typing = false
            startKeyPoll()
            log.debug("front \(app.bundleIdentifier ?? "?", privacy: .public): no Accessibility, counting keys")
            return
        }
        attach(to: app.processIdentifier)
        typing = evaluateFocus() ?? false
        log.debug("front \(app.bundleIdentifier ?? "?", privacy: .public): typing \(self.typing), observer \(self.observer != nil)")
    }

    /// Settings changed: start or stop and tell the bar.
    func settingsChanged() {
        frontmostChanged()
        onChange?()
    }

    /// The Control Strip button was pressed while typing: keep the bar up until the focus moves.
    func userBroughtBarBack() {
        guard typing else { return }
        heldBack = true
    }

    // MARK: Focus

    private func attach(to pid: pid_t) {
        let element = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(element, 0.25)
        appElement = element
        observedPid = pid
        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, _, _ in TypingWatcher.shared.focusMoved() }
        guard AXObserverCreate(pid, callback, &created) == .success, let observer = created else { return }
        AXObserverAddNotification(observer, element, kAXFocusedUIElementChangedNotification as CFString, nil)
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        self.observer = observer
    }

    private func detach() {
        if let observer = observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        observer = nil
        appElement = nil
        observedPid = 0
        stopKeyPoll()
    }

    private func focusMoved() {
        heldBack = false
        guard let inText = evaluateFocus() else { return }
        log.debug("focus moved: in text \(inText)")
        schedule(inText)
        // From one text field to another: `typing` stays, but the typing bar must read the new field.
        if inText && typing { onChange?() }
    }

    /// True in a text field, false elsewhere, nil when the app does not say (then keys are counted instead).
    private func evaluateFocus() -> Bool? {
        guard let app = appElement else { return false }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value) == .success,
              let focused = value, CFGetTypeID(focused) == AXUIElementGetTypeID() else {
            textElement = nil
            askForTree(app)
            startKeyPoll()
            return nil
        }
        stopKeyPoll()
        let element = focused as! AXUIElement
        let inText = Self.isTextInput(element)
        textElement = inText ? element : nil
        return inText
    }

    /// Electron apps build their accessibility tree only when asked (`AXManualAccessibility`, cheap). Only for
    /// the typing bar, once per process.
    private func askForTree(_ app: AXUIElement) {
        guard mode == .bar, observedPid != 0, !askedForTree.contains(observedPid) else { return }
        askedForTree.insert(observedPid)
        let result = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        log.debug("asked for the tree: \(result.rawValue)")
        if result == .success { refocusSoon() }
    }

    /// Chrome answers only the screen readers' `AXEnhancedUserInterface`, which costs it some memory: asked
    /// once the keys show that the person types there, once per process.
    private func askForTreeAsScreenReader() {
        guard mode == .bar, let app = appElement, observedPid != 0, !askedAsScreenReader.contains(observedPid) else { return }
        askedAsScreenReader.insert(observedPid)
        let result = AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        log.debug("asked for the tree as a screen reader: \(result.rawValue)")
        refocusSoon()
    }

    /// The tree takes a moment to exist: look at the focus again.
    private func refocusSoon() {
        let pid = observedPid
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self = self, self.observedPid == pid, let inText = self.evaluateFocus() else { return }
            self.schedule(inText)
        }
    }

    static func isTextInput(_ element: AXUIElement) -> Bool {
        func string(_ attribute: String) -> String? {
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
            return value as? String
        }
        return isTextInput(role: string(kAXRoleAttribute), subrole: string(kAXSubroleAttribute)) {
            var settable: DarwinBoolean = false
            var range: CFTypeRef?
            return AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &settable) == .success && settable.boolValue
                && AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &range) == .success
        }
    }

    /// Text fields, text areas, combo and search boxes; password fields never (no suggestions there); anything
    /// else whose value can be edited and that has a text selection (rich editors, web content).
    static func isTextInput(role: String?, subrole: String?, editable: () -> Bool) -> Bool {
        if subrole == (kAXSecureTextFieldSubrole as String) { return false }
        let textRoles = [kAXTextFieldRole as String, kAXTextAreaRole as String, kAXComboBoxRole as String, "AXSearchField"]
        if let role = role, textRoles.contains(role) { return true }
        if role == (kAXButtonRole as String) || role == (kAXMenuItemRole as String) { return false }
        return editable()
    }

    // MARK: Keys, for apps without an accessibility tree

    private func startKeyPoll() {
        guard keyPoll == nil else { return }
        lastKeyCount = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        keyTimes.removeAll()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in self?.pollKeys() }
        RunLoop.main.add(timer, forMode: .common)
        keyPoll = timer
    }

    private func stopKeyPoll() {
        keyPoll?.invalidate()
        keyPoll = nil
        keyTimes.removeAll()
    }

    private func pollKeys() {
        let count = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        let now = CACurrentMediaTime()
        let new = count &- lastKeyCount
        lastKeyCount = count
        if new > 0 && new < 50 { keyTimes.append(contentsOf: Array(repeating: now, count: Int(new))) }
        keyTimes.removeAll { now - $0 > 1.2 }
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let burst = Self.burstMeansTyping(keysInLastSecond: keyTimes.count)
        // The typing bar needs the field itself: the keys alone only ask the app for its tree.
        if mode == .bar {
            if burst { askForTreeAsScreenReader() }
            return
        }
        if burst {
            schedule(true)
        } else if idle > 4 {
            schedule(false)
        }
    }

    /// Three keys in a little over a second is typing; a lone shortcut is not.
    static func burstMeansTyping(keysInLastSecond: Int) -> Bool { keysInLastSecond >= 3 }

    // MARK: Applying

    /// Leaves 0.25 s after the focus lands in text and comes back 0.6 s after it leaves, so tabbing between
    /// fields or a quick click does not make the bar blink.
    private func schedule(_ inText: Bool) {
        guard inText != typing else {
            pending?.cancel()
            pending = nil
            return
        }
        guard pending == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.pending = nil
            self.typing = inText
            log.debug("typing \(inText)")
            if !inText { self.heldBack = false }
            self.onChange?()
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (inText ? 0.25 : 0.6), execute: work)
    }
}
