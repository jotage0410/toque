//
//  TypingBarItems.swift
//  Toque
//
//  The typing bar: while a text field has the focus, Toque stays and shows word suggestions and emoji in the
//  theme instead of giving the bar back to the system (TypingWatcher.swift decides when).
//
//  - "suggestions": three words, the same ones macOS offers (NSSpellChecker, the source of the stock bar).
//    A tap writes the word in the field. The item also holds the emoji strip.
//  - "emoji": opens the emoji strip in the suggestions; a long press opens the Mac's emoji window.
//
//  Privacy: the words before the caret (at most 200 characters) are read through Accessibility to ask macOS
//  for suggestions, kept in memory only and never logged; password fields are never read. The emoji you pick
//  here are remembered (the last 16) to come first next time.
//

import AppKit
import ApplicationServices
import os

private let log = Logger(subsystem: "io.github.jotage0410.Toque", category: "typing")

// MARK: - The text before the caret

/// The text just before the caret, as macOS needs it for suggestions.
struct CaretContext: Equatable {
    /// At most `limit` UTF-16 units before the caret, starting on a whole character.
    let text: String
    /// Where `text` starts in the field, in UTF-16 units.
    let start: Int

    static let limit = 200

    var caret: Int { start + (text as NSString).length }

    /// The window of `full` that ends at `caret` (UTF-16), or nil when the caret is outside the text.
    static func window(of full: String, caret: Int) -> CaretContext? {
        let ns = full as NSString
        guard caret >= 0, caret <= ns.length else { return nil }
        var start = max(0, caret - limit)
        if start > 0 {
            // Never start inside an emoji or an accented letter made of two code units.
            let sequence = ns.rangeOfComposedCharacterSequence(at: start)
            if sequence.location < start { start = min(caret, NSMaxRange(sequence)) }
        }
        return CaretContext(text: ns.substring(with: NSRange(location: start, length: caret - start)), start: start)
    }

    /// A window read straight from the app, which may begin with half of a character: that half goes.
    static func trimmed(_ text: String, start: Int) -> CaretContext {
        var text = text
        var start = start
        while let first = text.utf16.first, first == 0xFFFD || (0xDC00...0xDFFF).contains(first) {
            text = String(text.dropFirst())
            start += 1
        }
        return CaretContext(text: text, start: start)
    }
}

/// One word on the bar.
struct Suggestion: Equatable {
    /// What goes into the field, with the space macOS adds after it ("faculdade ").
    let text: String
    /// What it replaces in the context's text (UTF-16): the word being typed, or nothing after a space.
    let range: NSRange
    /// What the button shows: the word without the space, the word as typed between quotes.
    let label: String

    init(text: String, range: NSRange, context: String) {
        self.text = text
        self.range = range
        let ns = context as NSString
        let typed = NSMaxRange(range) <= ns.length ? ns.substring(with: range) : ""
        label = Suggestion.label(for: text, replacing: typed)
    }

    /// The stock bar shows the word you typed between quotes, so you can keep it as it is.
    static func label(for replacement: String, replacing typed: String) -> String {
        let word = replacement.trimmingCharacters(in: .whitespacesAndNewlines)
        return !typed.isEmpty && word == typed ? "\u{201C}\(word)\u{201D}" : word
    }

    /// Where it goes in the field (UTF-16): `range` moved by where the context starts.
    func target(in context: CaretContext) -> NSRange {
        NSRange(location: context.start + range.location, length: range.length)
    }

    /// macOS' candidates, the first `count` that say something.
    static func list(_ results: [NSTextCheckingResult], context: String, count: Int) -> [Suggestion] {
        var seen = Set<String>()
        var list: [Suggestion] = []
        for result in results {
            guard let text = result.replacementString, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            let suggestion = Suggestion(text: text, range: result.range, context: context)
            guard seen.insert(suggestion.label).inserted else { continue }
            list.append(suggestion)
            if list.count == count { break }
        }
        return list
    }
}

// MARK: - Emoji

enum EmojiPalette {
    /// What the strip offers after the ones you used: faces, hands and hearts first, as people send them.
    static let common: [String] = [
        "😂", "❤️", "😍", "🙏", "😭", "😊", "👍", "🔥", "🥰", "😘", "😅", "🤣", "✨", "🎉", "😎", "🤔",
        "🙌", "👏", "💪", "😢", "😡", "🥺", "😴", "🤩", "😇", "🙄", "😬", "🤝", "👀", "💯", "✅", "❌",
        "😁", "😉", "🙂", "😌", "😋", "😜", "🤪", "🤗", "🤭", "🫡", "🤫", "😶", "😐", "😏", "😒", "😔",
        "😮", "😱", "😳", "🥲", "😤", "🤯", "🥳", "🤓", "😷", "🤒", "🤠", "👋", "🤙", "👌", "✌️", "🤞",
        "👉", "👇", "☝️", "🫶", "💕", "💖", "💜", "💙", "💚", "💛", "🧡", "🖤", "🤍", "💔", "💥", "⭐️",
        "🌟", "☀️", "🌙", "🌈", "⚡️", "☕️", "🍕", "🍔", "🍺", "🍷", "🎂", "🎁", "⚽️", "🏆", "🎶", "📌",
        "📎", "💡", "💰", "🛒", "📦", "🚀", "✈️", "🏠", "📱", "💻", "📸", "📅", "⏰", "❗️", "❓", "➡️",
    ]

    static let maxRecents = 16

    /// `emoji` first, without repeating it, keeping `maxRecents`.
    static func recents(adding emoji: String, to list: [String]) -> [String] {
        Array(([emoji] + list.filter { $0 != emoji }).prefix(maxRecents))
    }

    /// The strip: the ones you used, then the common ones you did not.
    static func strip(recents: [String]) -> [String] {
        recents + common.filter { !recents.contains($0) }
    }
}

// MARK: - Reading and writing the field through Accessibility

enum FieldText {
    static func selectedRange(_ element: AXUIElement) -> NSRange? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &value) == .success,
              let raw = value, CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        guard AXValueGetValue(raw as! AXValue, .cfRange, &range) else { return nil }
        return NSRange(location: range.location, length: range.length)
    }

    /// `range` of the field's text: asked for that piece alone, or cut from the whole value.
    static func string(_ element: AXUIElement, in range: NSRange) -> String? {
        var cfRange = CFRange(location: range.location, length: range.length)
        if let parameter = AXValueCreate(.cfRange, &cfRange) {
            var value: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString, parameter, &value) == .success,
               let string = value as? String {
                return string
            }
        }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value) == .success,
              let full = value as? NSString, NSMaxRange(range) <= full.length else { return nil }
        return full.substring(with: range)
    }

    /// The words before the caret; nil with a selection (no suggestions then) or when the app does not say.
    static func caretContext(_ element: AXUIElement) -> CaretContext? {
        guard let selection = selectedRange(element), selection.length == 0, selection.location >= 0 else { return nil }
        let start = max(0, selection.location - CaretContext.limit)
        guard let text = string(element, in: NSRange(location: start, length: selection.location - start)) else { return nil }
        return CaretContext.trimmed(text, start: start)
    }

    @discardableResult
    static func select(_ element: AXUIElement, _ range: NSRange) -> Bool {
        var cfRange = CFRange(location: range.location, length: range.length)
        guard let value = AXValueCreate(.cfRange, &cfRange) else { return false }
        return AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, value) == .success
    }

    static func replaceSelection(_ element: AXUIElement, with text: String) -> Bool {
        AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, text as CFString) == .success
    }
}

/// Typing as the keyboard does, for the apps that do not take text through Accessibility.
enum Keystrokes {
    static func type(_ text: String) {
        let source = CGEventSource(stateID: .hidSystemState)
        let units = Array(text.utf16)
        // An event carries at most 20 code units; 16 keeps every emoji whole.
        var index = 0
        while index < units.count {
            var end = min(units.count, index + 16)
            if end < units.count, (0xDC00...0xDFFF).contains(units[end]) { end -= 1 }
            var chunk = Array(units[index..<end])
            for keyDown in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: keyDown)
                event?.flags = []
                event?.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: &chunk)
                event?.post(tap: .cghidEventTap)
            }
            index = end
        }
    }

    static func deleteBackward(_ count: Int) {
        guard count > 0 else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        for _ in 0..<count {
            for keyDown in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: 51, keyDown: keyDown)
                event?.flags = []
                event?.post(tap: .cghidEventTap)
            }
        }
    }
}

// MARK: - The engine

/// Follows the focused field while the typing bar shows, asks macOS for suggestions and writes the chosen one.
final class TypingSuggestions {
    static let shared = TypingSuggestions()

    /// How the field should change: what the decision below needs to know about it afterwards.
    enum Outcome: Equatable {
        case done
        case typeOverSelection
        case deleteThenType(Int)
        case leave
    }

    private(set) var suggestions: [Suggestion] = []
    private(set) var showsEmoji = false
    /// A suggestions item is on the bar right now (TouchBarController): the emoji button opens its strip.
    var isOnBar = false

    private var element: AXUIElement?
    private var context: CaretContext?
    private var timer: Timer?
    private var asked = 0
    private let documentTag = NSSpellChecker.uniqueSpellDocumentTag()
    private let items = NSHashTable<SuggestionsBarItem>.weakObjects()
    /// The most words an item on the bar asks for.
    var wanted: Int { max(1, items.allObjects.map(\.count).max() ?? 3) }

    @UserDefault(key: "io.github.jotage0410.toque.typing.recentEmoji", defaultValue: [])
    private var recentEmoji: [String]

    var emojiStrip: [String] { EmojiPalette.strip(recents: recentEmoji) }

    private init() {}

    func register(_ item: SuggestionsBarItem) {
        items.add(item)
    }

    /// The field to follow, or nil when the typing bar goes away.
    func follow(_ field: AXUIElement?) {
        if let field = field, let current = element, CFEqual(field, current) { return }
        showingExamples = false
        element = field
        context = nil
        suggestions = []
        timer?.invalidate()
        timer = nil
        if field == nil {
            showsEmoji = false
            publish()
            return
        }
        AXUIElementSetMessagingTimeout(field!, 0.2)
        // Five looks a second at where the caret is; macOS is asked again only when the text before it changed.
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in self?.look() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        look()
        publish()
    }

    private func look(force: Bool = false) {
        guard let field = element else { return }
        let now = FieldText.caretContext(field)
        guard force || now != context else { return }
        context = now
        guard let context = now else {
            suggestions = []
            publish()
            return
        }
        asked += 1
        let ask = asked
        let text = context.text
        let count = wanted
        NSSpellChecker.shared.requestCandidates(forSelectedRange: NSRange(location: (text as NSString).length, length: 0), in: text,
                                                types: NSTextCheckingAllSystemTypes, options: nil,
                                                inSpellDocumentWithTag: documentTag) { [weak self] _, results in
            let list = Suggestion.list(results, context: text, count: count)
            DispatchQueue.main.async {
                guard let self = self, ask == self.asked else { return }
                self.suggestions = list
                self.publish()
            }
        }
    }

    private func publish() {
        items.allObjects.forEach { $0.refresh() }
    }

    /// Example words for `toque://typing`: what macOS predicts at the start of a sentence, in the Mac's
    /// language. Tapping them writes nothing.
    private var showingExamples = false

    func showExamples() {
        guard !showingExamples else { return }
        follow(nil)
        showingExamples = true
        asked += 1
        let ask = asked
        let count = wanted
        NSSpellChecker.shared.requestCandidates(forSelectedRange: NSRange(location: 0, length: 0), in: "",
                                                types: NSTextCheckingAllSystemTypes, options: nil,
                                                inSpellDocumentWithTag: documentTag) { [weak self] _, results in
            let list = Suggestion.list(results, context: "", count: count)
            DispatchQueue.main.async {
                guard let self = self, ask == self.asked, self.showingExamples else { return }
                self.suggestions = list
                self.publish()
            }
        }
    }

    // MARK: Writing

    func choose(_ index: Int) {
        guard suggestions.indices.contains(index), let field = element, let context = context else { return }
        write(suggestions[index], in: context, field: field)
    }

    /// Replaces the word through Accessibility, checking the result, or types it as the keyboard would.
    private func write(_ suggestion: Suggestion, in context: CaretContext, field: AXUIElement) {
        let target = suggestion.target(in: context)
        let selected = target.length == 0 || (FieldText.select(field, target) && FieldText.selectedRange(field) == target)
        var replaced = false
        if selected { replaced = FieldText.replaceSelection(field, with: suggestion.text) }
        let after = FieldText.selectedRange(field)
        let outcome = Self.outcome(target: target, text: suggestion.text, selected: selected, replaced: replaced,
                                   selectionAfter: after, caretBefore: context.caret,
                                   typedLength: (context.text as NSString).substring(with: suggestion.range).count)
        log.debug("suggestion: \(String(describing: outcome), privacy: .public)")
        switch outcome {
        case .done, .leave: break
        case .typeOverSelection: Keystrokes.type(suggestion.text)
        case let .deleteThenType(count):
            Keystrokes.deleteBackward(count)
            Keystrokes.type(suggestion.text)
        }
        lookSoon()
    }

    /// What is left to do after trying Accessibility, from where the selection ended up:
    /// - the caret right after the new text: done;
    /// - the word still selected (or the caret still where it was, with nothing to replace): type over it;
    /// - the word could not be selected, the caret after it: delete it with the keyboard and type;
    /// - anything else: leave the field alone rather than write in the wrong place.
    static func outcome(target: NSRange, text: String, selected: Bool, replaced: Bool, selectionAfter: NSRange?,
                        caretBefore: Int, typedLength: Int) -> Outcome {
        let end = target.location + (text as NSString).length
        if replaced, selectionAfter == NSRange(location: end, length: 0) { return .done }
        if selected {
            if target.length > 0, selectionAfter == target { return .typeOverSelection }
            if target.length == 0, selectionAfter == NSRange(location: caretBefore, length: 0) { return .typeOverSelection }
            return replaced && selectionAfter == nil ? .done : .leave
        }
        if NSMaxRange(target) == caretBefore, selectionAfter == NSRange(location: caretBefore, length: 0) {
            return .deleteThenType(typedLength)
        }
        return .leave
    }

    private func lookSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in self?.look(force: true) }
    }

    // MARK: Emoji

    /// The emoji button: the strip in the suggestions, or the Mac's emoji window when there is no strip.
    func emojiButtonTapped() {
        guard isOnBar, element != nil || showingExamples else { return Self.openEmojiWindow() }
        showsEmoji.toggle()
        publish()
    }

    /// `toque://typing?emoji=1`: the example bar with the emoji strip open.
    func showEmojiExample() {
        guard showingExamples || element != nil else { return }
        showsEmoji = true
        publish()
    }

    func showWords() {
        showsEmoji = false
        publish()
    }

    func pick(_ emoji: String) {
        // No field (the field went away, or the example bar): nothing is written anywhere.
        guard let field = element else { return }
        recentEmoji = EmojiPalette.recents(adding: emoji, to: recentEmoji)
        guard let context = context else { return Keystrokes.type(emoji) }
        let insertion = Suggestion(text: emoji, range: NSRange(location: (context.text as NSString).length, length: 0), context: context.text)
        write(insertion, in: context, field: field)
    }

    /// The Mac's own emoji window at the caret (Control-Command-Space).
    static func openEmojiWindow() {
        GenericKeyCombo(keyCode: 49, modifiers: ["control", "command"]).send()
    }
}

// MARK: - The bar items

/// The words (and the emoji strip) in the theme: as many buttons as `count`, sharing the free middle.
final class SuggestionsBarItem: NSCustomTouchBarItem, FillsMiddle {
    let count: Int
    /// The theme, as ItemStyle gives it to every button of the bar.
    var style: ((CustomButtonTouchBarItem) -> Void)? {
        didSet { (words + [keyboardButton]).forEach { style?($0) } }
    }

    private let stack = NSStackView()
    private var words: [CustomButtonTouchBarItem] = []
    private lazy var keyboardButton: CustomButtonTouchBarItem = {
        let button = CustomButtonTouchBarItem(identifier: NSTouchBarItem.Identifier(identifier.rawValue + ".abc"), title: "")
        button.image = IconLibrary.image(named: "keyboard")
        if button.image == nil { button.title = "ABC" }
        button.actions = [ItemAction(trigger: .singleTap) { TypingSuggestions.shared.showWords() }]
        button.setWidth(value: 56)
        style?(button)
        return button
    }()
    /// The emoji strip: a scrubber, the Touch Bar's own scrolling list (an NSScrollView fades its edge to
    /// black, a dark band on a light theme). Its order stays put while it is open.
    private var emojiShown: [String] = []
    private var emojiOpen = false
    private static let emojiCell = NSUserInterfaceItemIdentifier("emoji")
    private lazy var emojiScrubber: NSScrubber = {
        let scrubber = NSScrubber()
        scrubber.register(NSScrubberTextItemView.self, forItemIdentifier: Self.emojiCell)
        let layout = NSScrubberFlowLayout()
        layout.itemSize = NSSize(width: 40, height: TouchBarMetrics.height)
        layout.itemSpacing = 2
        scrubber.scrubberLayout = layout
        scrubber.mode = .free
        scrubber.selectionBackgroundStyle = nil
        scrubber.selectionOverlayStyle = nil
        scrubber.showsAdditionalContentIndicators = false
        scrubber.backgroundColor = .clear
        scrubber.dataSource = self
        scrubber.delegate = self
        scrubber.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        scrubber.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        return scrubber
    }()

    init(identifier: NSTouchBarItem.Identifier, count: Int) {
        self.count = max(1, min(count, 6))
        super.init(identifier: identifier)
        stack.orientation = .horizontal
        stack.distribution = .fillEqually
        stack.spacing = TouchBarMotion.style == .elastica ? 6 : TouchBarMetrics.stackSpacing
        // Empty slots keep their place, as on the stock bar.
        stack.detachesHiddenViews = false
        for index in 0..<self.count {
            let button = CustomButtonTouchBarItem(identifier: NSTouchBarItem.Identifier("\(identifier.rawValue).\(index)"), title: "")
            button.actions = [ItemAction(trigger: .singleTap) { TypingSuggestions.shared.choose(index) }]
            // A long word ends in "…" instead of widening the bar past the panel.
            TabsBarItem.shrinks(button)
            words.append(button)
            stack.addArrangedSubview(button.view)
        }
        // Like the palco: a view with no width of its own takes the whole free middle (a stack straight on
        // the bar would size the bar to its words and leave the rest of it black), and gives way first when
        // the bar is full.
        let room = NSView(frame: NSRect(x: 0, y: 0, width: CGFloat(self.count) * 90, height: TouchBarMetrics.height))
        stack.frame = room.bounds
        stack.autoresizingMask = [.width, .height]
        room.addSubview(stack)
        room.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        room.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        let wide = room.widthAnchor.constraint(greaterThanOrEqualToConstant: CGFloat(self.count) * 90)
        wide.priority = NSLayoutConstraint.Priority(240)
        wide.isActive = true
        view = room
        TypingSuggestions.shared.register(self)
        refresh()
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The engine changed: words or emoji.
    func refresh() {
        let engine = TypingSuggestions.shared
        if engine.showsEmoji {
            showEmoji(engine.emojiStrip)
            return
        }
        if emojiOpen {
            emojiOpen = false
            arrange(words.map(\.view))
            stack.distribution = .fillEqually
        }
        for (index, button) in words.enumerated() {
            let suggestion = index < engine.suggestions.count ? engine.suggestions[index] : nil
            button.title = suggestion?.label ?? ""
            button.view.alphaValue = suggestion == nil ? 0 : 1
        }
    }

    private func showEmoji(_ strip: [String]) {
        guard !emojiOpen else { return }
        emojiOpen = true
        emojiShown = strip
        emojiScrubber.reloadData()
        emojiScrubber.scrollItem(at: 0, to: .leading)
        stack.distribution = .fill
        arrange([keyboardButton.view, emojiScrubber])
    }

    /// Swaps what the stack shows. (setViews(_:in:) only touches a gravity area, and the words are not in
    /// one: they stayed and squeezed the emoji to nothing.)
    private func arrange(_ views: [NSView]) {
        for view in stack.arrangedSubviews {
            stack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        views.forEach(stack.addArrangedSubview)
    }
}

extension SuggestionsBarItem: NSScrubberDataSource, NSScrubberDelegate {
    func numberOfItems(for _: NSScrubber) -> Int {
        emojiShown.count
    }

    func scrubber(_ scrubber: NSScrubber, viewForItemAt index: Int) -> NSScrubberItemView {
        let cell = scrubber.makeItem(withIdentifier: Self.emojiCell, owner: nil) as? NSScrubberTextItemView ?? NSScrubberTextItemView()
        cell.textField.font = NSFont.systemFont(ofSize: 21)
        cell.textField.alignment = .center
        cell.title = emojiShown.indices.contains(index) ? emojiShown[index] : ""
        return cell
    }

    func scrubber(_ scrubber: NSScrubber, didSelectItemAt index: Int) {
        guard emojiShown.indices.contains(index) else { return }
        TypingSuggestions.shared.pick(emojiShown[index])
        // So the same emoji can be tapped again.
        scrubber.selectedIndex = -1
    }
}
