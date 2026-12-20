//
//  TypingWatcher.swift
//  Toque
//
//  The stock Touch Bar changes with what you do: typing suggestions while you write, the app's own buttons
//  elsewhere. Toque covers the whole bar, so while a text field of another app has the focus it steps aside
//  (the bar shrinks to its Control Strip button) and the suggestions show; it comes back when the focus leaves.
//
//  Privacy: it reads where the focus is (Accessibility: the role of the focused element), never the text. Without
//  the Accessibility permission, and in apps that keep their accessibility tree to themselves (Chrome, Electron),
//  it goes by how often a key goes down, never which key.
//

import AppKit
import ApplicationServices
import os

private let log = Logger(subsystem: "io.github.jotage0410.Toque", category: "typing")

final class TypingWatcher {
    static let shared = TypingWatcher()

    /// Called on the main queue when `isTyping` changes.
    var onChange: (() -> Void)?

    /// True while Toque should step aside for typing.
    var isTyping: Bool { typing && !heldBack }

    /// True while typing is judged from the rhythm of the keys, because the focus cannot be read.
    var isGuessingFromKeys: Bool { keyPoll != nil }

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

    private init() {}

    /// Whether the feature may run: the setting and a real Touch Bar. Without the Accessibility permission it
    /// still works, from the rhythm of the keys alone.
    var isActive: Bool {
        AppSettings.stepAsideWhileTyping && BarOutput.current == .touchBar
    }

    /// The front app changed: watch the new one and decide at once (no delay), before the bar is laid out,
    /// so switching to an app whose text field has the focus does not flash Toque's bar first.
    func frontmostChanged() {
        detach()
        pending?.cancel()
        heldBack = false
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
        let before = isTyping
        frontmostChanged()
        if isTyping != before { onChange?() }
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
    }

    /// True in a text field, false elsewhere, nil when the app does not say (then keys are counted instead).
    private func evaluateFocus() -> Bool? {
        guard let app = appElement else { return false }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value) == .success,
              let focused = value, CFGetTypeID(focused) == AXUIElementGetTypeID() else {
            startKeyPoll()
            return nil
        }
        stopKeyPoll()
        return Self.isTextInput(focused as! AXUIElement)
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
        if Self.burstMeansTyping(keysInLastSecond: keyTimes.count) {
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
            let before = self.isTyping
            self.typing = inText
            log.debug("typing \(inText)")
            if !inText { self.heldBack = false }
            if self.isTyping != before { self.onChange?() }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (inText ? 0.25 : 0.6), execute: work)
    }
}
