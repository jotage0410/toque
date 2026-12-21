//
//  AppBarItems.swift
//  Toque
//
//  The app's bar, in the theme: while one of the apps in `AppBars.all` is in front, the middle of the bar becomes that
//  app's buttons drawn like the rest of the bar, instead of Toque's own middle or the app's stock bar.
//  Esc and everything on the left and right stay. A preset with its own buttons for the app (`matchAppId`)
//  keeps them instead; "Use …'s own Touch Bar" still gives the app its stock bar.
//
//  - "browserTabs": the tabs of the front browser window, around the one you are on; a tap switches to the
//    tab, a tap on the current one goes to the address bar. Read with AppleScript (macOS asks once whether
//    Toque may control the browser); the titles stay in memory and are never logged.
//

import AppKit
import Carbon.HIToolbox
import os

private let log = Logger(subsystem: "io.github.jotage0410.Toque", category: "apps")

// MARK: - Keys by the character they type

/// Shortcuts by the character they type, so ⌘[ is ⌘[ on any layout: on a Brazilian keyboard "[" is on
/// another key than on a US one, and a key code alone would press something else.
enum KeyLayout {
    /// Keys of the numeric keypad: on a Brazilian keyboard the first key that types "/" is the keypad's, and
    /// some apps tell its ⌘/ apart from the main one.
    static let keypad: Set<CGKeyCode> = [65, 67, 69, 71, 75, 76, 78, 81, 82, 83, 84, 85, 86, 87, 88, 89, 91, 92]

    /// The key that types `character` without modifiers on the current layout, off the numeric keypad.
    static func keyCode(for character: String) -> CGKeyCode? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        return data.withUnsafeBytes { raw -> CGKeyCode? in
            guard let layout = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return nil }
            for code in 0..<128 where !keypad.contains(CGKeyCode(code)) && typed(by: UInt16(code), in: layout) == character {
                return CGKeyCode(code)
            }
            return nil
        }
    }

    private static func typed(by code: UInt16, in layout: UnsafePointer<UCKeyboardLayout>) -> String? {
        var deadKeys: UInt32 = 0
        var characters = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
                                    OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, characters.count, &length, &characters)
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length)
    }

    /// Presses the modifiers with the key that types `character`, or with the US key when no key types it
    /// alone (a dead key: ` on a Brazilian keyboard).
    static func press(_ character: String, _ modifiers: [String], usKey: CGKeyCode? = nil) {
        // "S" is the s key: Shift is a modifier, not part of the character.
        let wanted = character.lowercased()
        guard let code = keyCode(for: wanted) ?? usKey ?? usKeyCodes[wanted] else {
            log.info("no key types \(character, privacy: .public)")
            return
        }
        GenericKeyCombo(keyCode: code, modifiers: modifiers, character: wanted).send()
    }

    /// What the key types without modifiers on the current layout, for checking a shortcut found by character.
    static func character(typedBy code: CGKeyCode) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        return data.withUnsafeBytes { raw in
            raw.bindMemory(to: UCKeyboardLayout.self).baseAddress.flatMap { typed(by: code, in: $0) }
        }
    }

    /// Where each character is on a US keyboard, and the keys that type no character.
    static let usKeyCodes: [String: CGKeyCode] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12,
        "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23,
        "=": 24, "9": 25, "7": 26, "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34,
        "p": 35, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43, "/": 44, "n": 45, "m": 46,
        ".": 47, "`": 50, " ": 49, "space": 49, "return": 36, "tab": 48, "delete": 51, "esc": 53,
        "left": 123, "right": 124, "down": 125, "up": 126, "pageup": 116, "pagedown": 121,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100, "f9": 101,
        "f10": 109, "f11": 103, "f12": 111,
    ]
}

// MARK: - The browser's tabs

/// The tabs of the front browser window, read with AppleScript while a tabs item is on the bar.
final class BrowserTabs {
    static let shared = BrowserTabs()

    enum Family: Equatable { case chromium, safari }

    /// Browsers whose tabs Toque reads: Chrome and the browsers built on it that keep its AppleScript, and Safari.
    static func family(of bundleIdentifier: String) -> Family? {
        switch bundleIdentifier {
        case "com.apple.Safari", "com.apple.SafariTechnologyPreview":
            return .safari
        case "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.dev", "com.google.Chrome.canary",
             "com.brave.Browser", "com.microsoft.edgemac", "com.vivaldi.Vivaldi", "org.chromium.Chromium":
            return .chromium
        default:
            return nil
        }
    }

    /// The window's tab titles and the one you are on (0-based).
    private(set) var titles: [String] = []
    private(set) var current = 0

    private let items = NSHashTable<TabsBarItem>.weakObjects()
    private var timer: Timer?
    private var browser: String?
    private var reading = false
    /// Browsers that said no to AppleScript: not asked again until Toque restarts.
    private var refused: Set<String> = []
    private var scripts: [String: NSAppleScript] = [:]

    private init() {
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            self?.frontChanged()
        }
    }

    func register(_ item: TabsBarItem) {
        items.add(item)
        frontChanged()
    }

    private func frontChanged() {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let wanted = front.flatMap { Self.family(of: $0) == nil ? nil : $0 }
        guard wanted != browser || (wanted != nil && timer == nil) else { return }
        browser = wanted
        titles = []
        current = 0
        timer?.invalidate()
        timer = nil
        publish()
        guard wanted != nil else { return }
        let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in self?.read() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        read()
    }

    /// A tabs item came onto the bar or left it: read at once instead of waiting for the timer.
    func placementChanged() {
        if timer != nil { read() }
    }

    /// True while one of the items is on the bar. Off it (you are typing, another app's bar, the bars turned
    /// off) its view has no window, and the browser is not asked.
    static func anyOnBar(_ items: [TabsBarItem]) -> Bool {
        items.contains { $0.view.window != nil }
    }

    /// Asks the browser for its tabs, off the main thread; only while it is in front, so it is never launched,
    /// and only while the tabs are on the bar.
    private func read() {
        guard items.count > 0 else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard Self.anyOnBar(items.allObjects) else { return }
        guard let browser = browser, let family = Self.family(of: browser), !refused.contains(browser), !reading,
              NSWorkspace.shared.frontmostApplication?.bundleIdentifier == browser else { return }
        reading = true
        DispatchQueue.appleScriptQueue.async { [weak self] in
            guard let self = self else { return }
            var error: NSDictionary?
            let output = self.script(for: browser, family: family)?.executeAndReturnError(&error)
            let code = error?[NSAppleScript.errorNumber] as? Int
            let parsed = output?.stringValue.map(Self.parse)
            DispatchQueue.main.async {
                self.reading = false
                if code == -1743 || code == -1744 {
                    // Not allowed to control the browser (System Settings > Privacy & Security > Automation).
                    self.refused.insert(browser)
                    log.info("not allowed to read the tabs of \(browser, privacy: .public)")
                }
                guard browser == self.browser, code != Self.tooSlow else { return }
                let (titles, current) = parsed ?? ([], 0)
                guard titles != self.titles || current != self.current else { return }
                self.titles = titles
                self.current = current
                self.publish()
            }
        }
    }

    /// "index\ntitle\ntitle…" from the script: the current tab (1-based) and every title.
    static func parse(_ output: String) -> ([String], Int) {
        let lines = output.components(separatedBy: "\n")
        guard let first = lines.first, let index = Int(first.trimmingCharacters(in: .whitespaces)) else { return ([], 0) }
        let titles = Array(lines.dropFirst())
        return (titles, min(max(index - 1, 0), max(titles.count - 1, 0)))
    }

    /// Seconds a browser has to answer. The scripts share one queue with every AppleScript item, and a busy
    /// browser once took a minute to answer the first question: past this, the bar keeps the tabs it has.
    static let patience = 3
    /// AppleScript's "the browser did not answer in time".
    static let tooSlow = -1712

    /// The script that reads the front window's tabs.
    static func readSource(browser: String, family: Family) -> String {
        let (index, title) = family == .chromium ? ("active tab index", "title") : ("index of current tab", "name")
        return """
        tell application id "\(browser)"
            with timeout of \(patience) seconds
                if (count of windows) is 0 then return ""
                set w to front window
                set out to (\(index) of w) as text
                repeat with t in (tabs of w)
                    set out to out & linefeed & (\(title) of t)
                end repeat
                return out
            end timeout
        end tell
        """
    }

    /// The script that switches to a tab (0-based).
    static func chooseSource(browser: String, family: Family, index: Int) -> String {
        let change = family == .chromium
            ? "set active tab index of front window to \(index + 1)"
            : "tell front window to set current tab to tab \(index + 1)"
        return """
        tell application id "\(browser)"
            with timeout of \(patience) seconds
                \(change)
            end timeout
        end tell
        """
    }

    private func script(for browser: String, family: Family) -> NSAppleScript? {
        if let script = scripts[browser] { return script }
        let script = NSAppleScript(source: Self.readSource(browser: browser, family: family))
        scripts[browser] = script
        return script
    }

    /// Switches to a tab (0-based), or goes to the address bar when it is the current one.
    func choose(_ index: Int) {
        guard let browser = browser, let family = Self.family(of: browser), titles.indices.contains(index) else { return }
        if index == current {
            KeyLayout.press("l", ["command"], usKey: 37)
            return
        }
        let source = Self.chooseSource(browser: browser, family: family, index: index)
        current = index
        publish()
        DispatchQueue.appleScriptQueue.async { [weak self] in
            var error: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&error)
            DispatchQueue.main.async { self?.read() }
        }
    }

    private func publish() {
        items.allObjects.forEach { $0.refresh() }
    }

    /// Made-up tabs for toque://app, while no browser is in front.
    func showExamples() {
        guard browser == nil else { return }
        titles = ["Inbox (3)", "jotage0410/toque: A Touch Bar you design by asking Claude", "Pull requests · GitHub", "Music"]
        current = 1
        publish()
    }

    func endExamples() {
        guard browser == nil else { return }
        titles = []
        current = 0
        publish()
    }

    /// The tabs shown in `count` slots: the current one and its neighbours, as far from the edges as possible.
    static func window(count: Int, total: Int, current: Int) -> Range<Int> {
        guard total > 0, count > 0 else { return 0..<0 }
        let shown = min(count, total)
        let start = min(max(current - (shown - 1) / 2, 0), total - shown)
        return start..<(start + shown)
    }

    /// A title short enough for its slot.
    static func short(_ title: String, limit: Int) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit, limit > 1 else { return trimmed }
        return String(trimmed.prefix(limit - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

// MARK: - The tabs item

/// A view that says when it is put on the bar or taken off it.
final class PlacementView: NSView {
    var moved: ((Bool) -> Void)?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        moved?(window != nil)
    }
}

/// An item that takes the whole free middle of the bar (the typing suggestions, the browser's tabs): the bar
/// is laid out to the panel's width around it, and the theme reaches its buttons through `style`.
protocol FillsMiddle: AnyObject {
    var style: ((CustomButtonTouchBarItem) -> Void)? { get set }
}

/// {"type": "browserTabs", "count": 3}: the front browser window's tabs, as many as `count`, in the theme.
final class TabsBarItem: NSCustomTouchBarItem, FillsMiddle {
    let count: Int
    var style: ((CustomButtonTouchBarItem) -> Void)? {
        didSet {
            slots.forEach { style?($0) }
            slots.forEach(Self.shrinks)
        }
    }

    private let stack = NSStackView()
    private var slots: [CustomButtonTouchBarItem] = []
    private var shown: Range<Int> = 0..<0

    init(identifier: NSTouchBarItem.Identifier, count: Int) {
        self.count = max(1, min(count, 6))
        super.init(identifier: identifier)
        stack.orientation = .horizontal
        stack.distribution = .fillEqually
        stack.spacing = TouchBarMotion.style == .elastica ? 6 : TouchBarMetrics.stackSpacing
        stack.detachesHiddenViews = false
        for slot in 0..<self.count {
            let button = CustomButtonTouchBarItem(identifier: NSTouchBarItem.Identifier("\(identifier.rawValue).\(slot)"), title: "")
            button.actions = [ItemAction(trigger: .singleTap) { [weak self] in
                guard let self = self else { return }
                if self.shown.isEmpty {
                    // No tabs to show (not allowed to read them yet): the address bar, as on the stock bar.
                    if slot == 0 { KeyLayout.press("l", ["command"], usKey: 37) }
                } else if slot < self.shown.count {
                    BrowserTabs.shared.choose(self.shown.lowerBound + slot)
                }
            }]
            Self.shrinks(button)
            slots.append(button)
            stack.addArrangedSubview(button.view)
        }
        // A view with no width of its own takes the free middle (see SuggestionsBarItem).
        let room = PlacementView(frame: NSRect(x: 0, y: 0, width: CGFloat(self.count) * 90, height: TouchBarMetrics.height))
        stack.frame = room.bounds
        stack.autoresizingMask = [.width, .height]
        room.addSubview(stack)
        room.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        room.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        let wide = room.widthAnchor.constraint(greaterThanOrEqualToConstant: CGFloat(self.count) * 90)
        wide.priority = NSLayoutConstraint.Priority(240)
        wide.isActive = true
        room.moved = { onBar in
            log.debug("tabs \(onBar ? "on" : "off", privacy: .public) the bar")
            BrowserTabs.shared.placementChanged()
        }
        view = room
        BrowserTabs.shared.register(self)
        refresh()
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// A long title ends in "…" instead of widening the bar past the panel (which pushed the last item on the
    /// right off the bar).
    static func shrinks(_ button: CustomButtonTouchBarItem) {
        button.view.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
    }

    /// The tabs changed.
    func refresh() {
        let tabs = BrowserTabs.shared
        shown = BrowserTabs.window(count: count, total: tabs.titles.count, current: tabs.current)
        let limit = count <= 2 ? 24 : count == 3 ? 16 : 11
        if shown.isEmpty {
            let address = NSLocalizedString("Search or type a URL", bundle: L10n.bundle,
                                            comment: "Browser bar: the address bar, while the tabs cannot be read")
            for (slot, button) in slots.enumerated() {
                button.title = slot == 0 ? address : ""
                button.view.alphaValue = slot == 0 ? 0.55 : 0
            }
            return
        }
        for (slot, button) in slots.enumerated() {
            let index = shown.lowerBound + slot
            guard slot < shown.count else {
                button.title = ""
                button.view.alphaValue = 0
                continue
            }
            button.title = BrowserTabs.short(tabs.titles[index], limit: limit)
            button.view.alphaValue = index == tabs.current ? 1 : 0.55
        }
    }
}

// MARK: - The bars

/// Toque's bar for an app: its buttons, in the middle of the bar, while the app is in front.
struct AppBar {
    let name: String
    let matches: (String) -> Bool
    let items: () -> [BarItemDefinition]
}

enum AppBars {
    static let all: [AppBar] = [
        AppBar(name: "browser", matches: { BrowserTabs.family(of: $0) != nil }, items: {
            [back(), forward(),
             button("refresh", "reload") { KeyLayout.press("r", ["command"], usKey: 15) },
             BarItemDefinition(type: .browserTabs(count: 3), actions: [], action: .none, legacyLongAction: .none,
                               additionalParameters: [.align: .align(.center)]),
             button("plus", "+") { KeyLayout.press("t", ["command"], usKey: 17) }]
        }),
        AppBar(name: "finder", matches: { $0 == "com.apple.finder" }, items: {
            [back(), forward(),
             button("eye", "look") { GenericKeyCombo(keyCode: 49, modifiers: []).send() },
             button("app-grid", "icons") { KeyLayout.press("1", ["command"], usKey: 18) },
             button("list", "list") { KeyLayout.press("2", ["command"], usKey: 19) },
             button("columns", "columns") { KeyLayout.press("3", ["command"], usKey: 20) },
             button("folder-plus", "new") { KeyLayout.press("n", ["command", "shift"], usKey: 45) },
             button("trash", "trash") { GenericKeyCombo(keyCode: 51, modifiers: ["command"]).send() }]
        }),
        // Shortcuts as Apple lists them in Mail's and Notes' help (Keyboard shortcuts in Mail / Notes on Mac).
        AppBar(name: "mail", matches: { $0 == "com.apple.mail" }, items: {
            [button("compose", "new") { KeyLayout.press("n", ["command"], usKey: 45) },
             button("reply", "reply") { KeyLayout.press("r", ["command"], usKey: 15) },
             button("reply-all", "all") { KeyLayout.press("r", ["command", "shift"], usKey: 15) },
             button("forward", "fwd") { KeyLayout.press("f", ["command", "shift"], usKey: 3) },
             button("archive", "archive") { KeyLayout.press("a", ["command", "control"], usKey: 0) },
             button("mail", "unread") { KeyLayout.press("u", ["command", "shift"], usKey: 32) },
             button("download", "get mail") { KeyLayout.press("n", ["command", "shift"], usKey: 45) }]
        }),
        // VS Code's default keybindings (code.visualstudio.com/docs/reference/default-keybindings).
        AppBar(name: "vscode", matches: { ["com.microsoft.VSCode", "com.microsoft.VSCodeInsiders", "com.vscodium"].contains($0) }, items: {
            [button("command", "cmds") { KeyLayout.press("p", ["command", "shift"], usKey: 35) },
             button("document", "open") { KeyLayout.press("p", ["command"], usKey: 35) },
             button("sidebar", "side") { KeyLayout.press("b", ["command"], usKey: 11) },
             button("magnifier", "search") { KeyLayout.press("f", ["command", "shift"], usKey: 3) },
             button("split", "split") { KeyLayout.press("\\", ["command"], usKey: 42) },
             // ⌃`: where ` is a dead key (Brazilian, French…) no key types it alone, so the US key goes.
             button("terminal", "term") { KeyLayout.press("`", ["control"], usKey: 50) },
             button("arrow-left", "<") { KeyLayout.press("-", ["control"], usKey: 27) },
             button("arrow-right", ">") { KeyLayout.press("-", ["control", "shift"], usKey: 27) },
             button("play", "run") { GenericKeyCombo(keyCode: 96, modifiers: []).send() },
             text("//") { KeyLayout.press("/", ["command"], usKey: 44) }]
        }),
        AppBar(name: "notes", matches: { $0 == "com.apple.Notes" }, items: {
            [button("compose", "new") { KeyLayout.press("n", ["command"], usKey: 45) },
             text(NSLocalizedString("Title", bundle: L10n.bundle, comment: "Notes bar: the Title style")) {
                 KeyLayout.press("t", ["command", "shift"], usKey: 17)
             },
             text(NSLocalizedString("Heading", bundle: L10n.bundle, comment: "Notes bar: the Heading style")) {
                 KeyLayout.press("h", ["command", "shift"], usKey: 4)
             },
             text(NSLocalizedString("Body", bundle: L10n.bundle, comment: "Notes bar: the Body style")) {
                 KeyLayout.press("b", ["command", "shift"], usKey: 11)
             },
             button("checklist", "checklist") { KeyLayout.press("l", ["command", "shift"], usKey: 37) },
             button("table", "table") { KeyLayout.press("t", ["command", "option"], usKey: 17) },
             button("paperclip", "attach") { KeyLayout.press("a", ["command", "shift"], usKey: 0) },
             button("magnifier", "search") { KeyLayout.press("f", ["command", "option"], usKey: 3) }]
        }),
        // Shortcuts from Apple's "Keyboard shortcuts in Calendar on Mac".
        AppBar(name: "calendar", matches: { $0 == "com.apple.iCal" }, items: {
            [button("arrow-left", "<") { KeyLayout.press("left", ["command"]) },
             text(NSLocalizedString("Today", bundle: L10n.bundle, comment: "Calendar bar: go to today")) {
                 KeyLayout.press("t", ["command"], usKey: 17)
             },
             button("arrow-right", ">") { KeyLayout.press("right", ["command"]) },
             text(NSLocalizedString("Day", bundle: L10n.bundle, comment: "Calendar bar: Day view")) {
                 KeyLayout.press("1", ["command"], usKey: 18)
             },
             text(NSLocalizedString("Week", bundle: L10n.bundle, comment: "Calendar bar: Week view")) {
                 KeyLayout.press("2", ["command"], usKey: 19)
             },
             text(NSLocalizedString("Month", bundle: L10n.bundle, comment: "Calendar bar: Month view")) {
                 KeyLayout.press("3", ["command"], usKey: 20)
             },
             text(NSLocalizedString("Year", bundle: L10n.bundle, comment: "Calendar bar: Year view")) {
                 KeyLayout.press("4", ["command"], usKey: 21)
             },
             button("plus", "new") { KeyLayout.press("n", ["command"], usKey: 45) },
             button("magnifier", "search") { KeyLayout.press("f", ["command"], usKey: 3) }]
        }),
        // Shortcuts from Apple's "Keyboard shortcuts in Reminders on Mac".
        AppBar(name: "reminders", matches: { $0 == "com.apple.reminders" }, items: {
            [button("plus", "new") { KeyLayout.press("n", ["command"], usKey: 45) },
             button("circle-check", "done") { KeyLayout.press("c", ["command", "shift"], usKey: 8) },
             button("flag", "flag") { KeyLayout.press("f", ["command", "shift"], usKey: 3) },
             button("outdent", "<") { KeyLayout.press("[", ["command"], usKey: 33) },
             button("indent", ">") { KeyLayout.press("]", ["command"], usKey: 30) },
             button("list", "subtasks") { KeyLayout.press("e", ["command"], usKey: 14) },
             button("list-plus", "new list") { KeyLayout.press("n", ["command", "shift"], usKey: 45) },
             button("sidebar", "side") { KeyLayout.press("s", ["command", "option"], usKey: 1) }]
        }),
        // Shortcuts from Apple's "Keyboard shortcuts and gestures in Photos on Mac".
        AppBar(name: "photos", matches: { $0 == "com.apple.Photos" }, items: {
            [button("arrow-left", "<") { KeyLayout.press("left", []) },
             button("arrow-right", ">") { KeyLayout.press("right", []) },
             button("heart", "favorite") { KeyLayout.press(".", [], usKey: 47) },
             button("rotate-ccw", "rotate") { KeyLayout.press("r", ["command"], usKey: 15) },
             text(NSLocalizedString("Edit", bundle: L10n.bundle, comment: "Photos bar: open or close the editing view")) {
                 KeyLayout.press("return", [])
             },
             button("wand", "enhance") { KeyLayout.press("e", ["command"], usKey: 14) },
             button("crop", "crop") { KeyLayout.press("c", [], usKey: 8) },
             // The Delete key: Photos asks before deleting (⌘⌫ would not).
             button("trash", "delete") { KeyLayout.press("delete", []) }]
        }),
        // Obsidian's default hotkeys, as its own app registers them (Settings > Hotkeys shows the same).
        AppBar(name: "obsidian", matches: { $0 == "md.obsidian" }, items: {
            [button("arrow-left", "<") { KeyLayout.press("left", ["command", "option"]) },
             button("arrow-right", ">") { KeyLayout.press("right", ["command", "option"]) },
             button("plus", "new") { KeyLayout.press("n", ["command"], usKey: 45) },
             button("document", "open") { KeyLayout.press("o", ["command"], usKey: 31) },
             button("command", "cmds") { KeyLayout.press("p", ["command"], usKey: 35) },
             button("eye", "read") { KeyLayout.press("e", ["command"], usKey: 14) },
             button("checklist", "check") { KeyLayout.press("l", ["command"], usKey: 37) },
             button("link", "link") { KeyLayout.press("k", ["command"], usKey: 40) },
             button("magnifier", "search") { KeyLayout.press("f", ["command", "shift"], usKey: 3) },
             button("graph", "graph") { KeyLayout.press("g", ["command"], usKey: 5) }]
        }),
        // Zoom's macOS hot keys (support.zoom.com, "Using hot keys and keyboard shortcuts").
        AppBar(name: "zoom", matches: { $0 == "us.zoom.xos" }, items: {
            [button("microphone", "mute") { KeyLayout.press("a", ["command", "shift"], usKey: 0) },
             button("camera", "video") { KeyLayout.press("v", ["command", "shift"], usKey: 9) },
             button("screen-share", "share") { KeyLayout.press("s", ["command", "shift"], usKey: 1) },
             button("hand", "hand") { KeyLayout.press("y", ["option"], usKey: 16) },
             button("message", "chat") { KeyLayout.press("h", ["command", "shift"], usKey: 4) },
             button("user", "people") { KeyLayout.press("u", ["command"], usKey: 32) },
             button("app-grid", "view") { KeyLayout.press("w", ["command", "shift"], usKey: 13) },
             button("record", "record") { KeyLayout.press("r", ["command", "shift"], usKey: 15) }]
        }),
        // Microsoft's "Keyboard shortcuts for Microsoft Teams", Mac column (new Teams and classic).
        AppBar(name: "teams", matches: { ["com.microsoft.teams2", "com.microsoft.teams"].contains($0) }, items: {
            [button("microphone", "mute") { KeyLayout.press("m", ["command", "shift"], usKey: 46) },
             button("camera", "video") { KeyLayout.press("o", ["command", "shift"], usKey: 31) },
             button("screen-share", "share") { KeyLayout.press("e", ["command", "shift"], usKey: 14) },
             button("hand", "hand") { KeyLayout.press("k", ["command", "shift"], usKey: 40) },
             button("phone-off", "leave") { KeyLayout.press("h", ["command", "shift"], usKey: 4) },
             button("compose", "chat") { KeyLayout.press("n", ["command"], usKey: 45) },
             button("magnifier", "search") { KeyLayout.press("e", ["command"], usKey: 14) }]
        }),
        // Shortcuts from Apple's "Keyboard shortcuts in Keynote on Mac". New slide, duplicate and skip act on
        // the slides selected in the navigator on the left.
        AppBar(name: "keynote", matches: { $0 == "com.apple.iWork.Keynote" }, items: {
            [button("play", "play") { KeyLayout.press("p", ["command", "option"], usKey: 35) },
             button("arrow-left", "<") { KeyLayout.press("pageup", []) },
             button("arrow-right", ">") { KeyLayout.press("pagedown", []) },
             button("plus", "new") { KeyLayout.press("n", ["command", "shift"], usKey: 45) },
             button("copy", "dup") { KeyLayout.press("d", ["command"], usKey: 2) },
             button("eye-off", "skip") { KeyLayout.press("h", ["command", "shift"], usKey: 4) },
             button("group", "group") { KeyLayout.press("g", ["command", "option"], usKey: 5) },
             button("bold", "B") { KeyLayout.press("b", ["command"], usKey: 11) },
             comment()]
        }),
        // Shortcuts from Apple's "Keyboard shortcuts in Numbers on Mac", for the selected cells.
        AppBar(name: "numbers", matches: { $0 == "com.apple.iWork.Numbers" }, items: {
            [button("row-above", "row ^") { KeyLayout.press("up", ["option"]) },
             button("row-below", "row v") { KeyLayout.press("down", ["option"]) },
             button("column-left", "< col") { KeyLayout.press("left", ["option"]) },
             button("column-right", "col >") { KeyLayout.press("right", ["option"]) },
             text("=") { KeyLayout.press("=", [], usKey: 24) },
             button("sort", "sort") { KeyLayout.press("r", ["command", "shift"], usKey: 15) },
             button("filter", "filter") { KeyLayout.press("f", ["command", "option"], usKey: 3) },
             comment(),
             button("magnifier", "search") { KeyLayout.press("f", ["command"], usKey: 3) }]
        }),
        // The media keys, which Music follows wherever the focus is, then shortcuts from Apple's "Keyboard
        // shortcuts in Music on Mac".
        AppBar(name: "music", matches: { $0 == "com.apple.Music" }, items: {
            [media("previous", "<<", NX_KEYTYPE_PREVIOUS),
             media("play-pause", "play", NX_KEYTYPE_PLAY),
             media("next", ">>", NX_KEYTYPE_NEXT),
             button("volume-down", "vol -") { KeyLayout.press("down", ["command"]) },
             button("volume-up", "vol +") { KeyLayout.press("up", ["command"]) },
             button("target", "now") { KeyLayout.press("l", ["command"], usKey: 37) },
             button("mini-player", "mini") { KeyLayout.press("m", ["command", "option"], usKey: 46) },
             button("list-plus", "playlist") { KeyLayout.press("n", ["command"], usKey: 45) }]
        }),
    ]

    static func bar(for bundleIdentifier: String) -> AppBar? {
        all.first { $0.matches(bundleIdentifier) }
    }

    /// The bar shown by toque://app, whatever app is in front, for a few seconds.
    private(set) static var previewing: String?
    private static var previewEnd: DispatchWorkItem?

    static func preview(name: String, seconds: Double) {
        guard all.contains(where: { $0.name == name }) else { return }
        previewEnd?.cancel()
        previewing = name
        if name == "browser" { BrowserTabs.shared.showExamples() }
        TouchBarController.shared.updateActiveApp()
        let end = DispatchWorkItem {
            previewing = nil
            BrowserTabs.shared.endExamples()
            TouchBarController.shared.updateActiveApp()
        }
        previewEnd = end
        DispatchQueue.main.asyncAfter(deadline: .now() + min(max(seconds, 1), 60), execute: end)
    }

    private static func back() -> BarItemDefinition {
        button("arrow-left", "<") { KeyLayout.press("[", ["command"], usKey: 33) }
    }

    private static func forward() -> BarItemDefinition {
        button("arrow-right", ">") { KeyLayout.press("]", ["command"], usKey: 30) }
    }

    private static func text(_ title: String, _ press: @escaping () -> Void) -> BarItemDefinition {
        BarItemDefinition(type: .staticButton(title: title), actions: [Action(trigger: .singleTap, value: .custom(closure: press))],
                          action: .none, legacyLongAction: .none, additionalParameters: [.align: .align(.center)])
    }

    /// A new comment on the selection (⇧⌘K in Keynote and Numbers): the speech bubble, said as "Comment".
    private static func comment() -> BarItemDefinition {
        let name = NSLocalizedString("Comment", bundle: L10n.bundle,
                                     comment: "Keynote and Numbers bars: what VoiceOver says for the new comment button")
        return button("message", "comment", label: name) { KeyLayout.press("k", ["command", "shift"], usKey: 40) }
    }

    /// A media key (play, previous, next), as the bar's own media buttons send it.
    private static func media(_ icon: String, _ fallback: String, _ key: Int32) -> BarItemDefinition {
        let made = makeIconButton(icon, fallbackTitle: fallback, action: Action(trigger: .singleTap, value: .hidKey(keycode: key)),
                                  parameters: [.align: .align(.center)])
        return BarItemDefinition(type: made.item, actions: made.actions, action: made.legacyAction,
                                 legacyLongAction: made.legacyLongAction, additionalParameters: made.parameters)
    }

    private static func button(_ icon: String, _ fallback: String, label: String? = nil,
                               _ press: @escaping () -> Void) -> BarItemDefinition {
        var parameters: [GeneralParameters.CodingKeys: GeneralParameter] = [.align: .align(.center)]
        if let label { parameters[.label] = .text(label) }
        let made = makeIconButton(icon, fallbackTitle: fallback, action: Action(trigger: .singleTap, value: .custom(closure: press)),
                                  parameters: parameters)
        return BarItemDefinition(type: made.item, actions: made.actions, action: made.legacyAction,
                                 legacyLongAction: made.legacyLongAction, additionalParameters: made.parameters)
    }
}
