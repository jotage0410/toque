import AppKit
import XCTest
@testable import Toque

final class TouchBarVisibilityTests: XCTestCase {
    /// The centre of the bar is a stack view inside a scroll view whose frame is set once, from the size at
    /// creation (ScrollViewItem). A widget that starts hidden and appears with its first value must widen it,
    /// or it is clipped.
    func testShowingAViewWidensTheScrollingStack() {
        let widget = NSView()
        widget.translatesAutoresizingMaskIntoConstraints = false
        widget.widthAnchor.constraint(equalToConstant: 40).isActive = true
        widget.heightAnchor.constraint(equalToConstant: 30).isActive = true
        widget.isHidden = true
        let stack = NSStackView(views: [widget])
        let scroll = NSScrollView(frame: CGRect(origin: .zero, size: stack.fittingSize))
        scroll.documentView = stack
        XCTAssertEqual(stack.frame.width, 0)

        widget.setShownInBar(true)
        XCTAssertFalse(widget.isHidden)
        XCTAssertEqual(stack.frame.width, 40)

        widget.setShownInBar(false)
        XCTAssertTrue(widget.isHidden)
        XCTAssertEqual(stack.frame.width, 0)
    }

    func testAViewOutsideAScrollAreaIsOnlyShown() {
        let widget = NSView()
        widget.isHidden = true
        widget.setShownInBar(true)
        XCTAssertFalse(widget.isHidden)
    }

    // MARK: Stepping aside while typing

    func testTextFieldsCountAsTypingButPasswordsAndButtonsDoNot() {
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXTextField", subrole: nil) { false })
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXTextArea", subrole: nil) { false })
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXComboBox", subrole: nil) { false })
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXTextField", subrole: "AXSearchField") { false })
        XCTAssertFalse(TypingWatcher.isTextInput(role: "AXTextField", subrole: "AXSecureTextField") { true },
                       "no suggestions in a password field")
        XCTAssertFalse(TypingWatcher.isTextInput(role: "AXButton", subrole: nil) { true })
        XCTAssertFalse(TypingWatcher.isTextInput(role: "AXList", subrole: nil) { false })
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXGroup", subrole: nil) { true }, "a rich editor with an editable value")
    }

    // MARK: The typing bar

    func testTheTypingBarFallsBackToAppleWithoutAccessibility() {
        XCTAssertEqual(TypingMode.bar.effective(trusted: true), .bar)
        XCTAssertEqual(TypingMode.bar.effective(trusted: false), .system, "no permission: Apple's suggestions, not a bar that cannot write")
        XCTAssertEqual(TypingMode.system.effective(trusted: true), .system)
        XCTAssertEqual(TypingMode.keep.effective(trusted: false), .keep)
    }

    func testTheOldSwitchKeepsWhatThePersonChose() {
        XCTAssertEqual(TypingMode.migrated(stepAsideWhileTyping: nil), .bar, "never touched: the typing bar")
        XCTAssertEqual(TypingMode.migrated(stepAsideWhileTyping: true), .bar)
        XCTAssertEqual(TypingMode.migrated(stepAsideWhileTyping: false), .keep, "turned off: the bar stays as it is")
    }

    func testWhileTypingTheMiddleGivesWayUnlessThePresetDesignedItsOwn() {
        func shows(_ whileTyping: String? = nil, suggestions: Bool = false, automatic: Bool = false, centered: Bool = true,
                   forThisApp: Bool = false, typing: Bool, designed: Bool = false) -> Bool {
            TouchBarController.showsItem(whileTyping: whileTyping, isSuggestions: suggestions, isAutomatic: automatic, centered: centered,
                                         forThisApp: forThisApp, typing: typing, designed: designed)
        }
        // A preset that says nothing: the palco in the middle gives way, esc and the sliders stay.
        XCTAssertFalse(shows(typing: true), "the middle (palco) gives way while typing")
        XCTAssertTrue(shows(typing: false))
        XCTAssertTrue(shows(centered: false, typing: true), "left and right stay")
        XCTAssertTrue(shows(forThisApp: true, typing: true), "B I U for Word stay while typing in Word")
        XCTAssertTrue(shows(automatic: true, typing: true), "Toque's emoji and suggestions come in")
        XCTAssertFalse(shows(automatic: true, typing: false))
        // A preset with its own typing items: Toque adds nothing and hides nothing on its own.
        XCTAssertFalse(shows(automatic: true, typing: true, designed: true))
        XCTAssertTrue(shows(typing: true, designed: true))
        XCTAssertTrue(shows(suggestions: true, typing: true, designed: true))
        XCTAssertFalse(shows(suggestions: true, typing: false, designed: true), "suggestions only while typing")
        // The item says.
        XCTAssertTrue(shows("show", typing: true))
        XCTAssertFalse(shows("show", typing: false))
        XCTAssertFalse(shows("hide", centered: false, typing: true))
        XCTAssertTrue(shows("hide", typing: false))
        XCTAssertTrue(shows("keep", typing: true), "keep: the palco stays while typing")
    }

    func testAPresetPlacesItsOwnTypingItemsWithSuggestionsEmojiOrShow() throws {
        let json = #"""
        [{ "type": "suggestions" }, { "type": "staticButton", "title": "x", "whileTyping": "show" },
         { "type": "staticButton", "title": "y", "whileTyping": "hide" }, { "type": "staticButton", "title": "z" }]
        """#
        let items = try JSONDecoder().decode([BarItemDefinition].self, from: Data(json.utf8))
        XCTAssertEqual(items.map(TouchBarController.placesTypingItem), [true, true, false, false])
        guard case let .suggestions(count) = items[0].type else { return XCTFail("decoded as \(items[0].type)") }
        XCTAssertEqual(count, 3)
        XCTAssertEqual(items[2].text(.whileTyping), "hide")
        let emoji = TouchBarController.emojiButton()
        let definition = BarItemDefinition(type: emoji.item, actions: emoji.actions, action: emoji.legacyAction,
                                           legacyLongAction: emoji.legacyLongAction, additionalParameters: emoji.parameters)
        XCTAssertTrue(TouchBarController.placesTypingItem(definition), "an emoji button placed by hand")
        XCTAssertEqual(emoji.actions.map(\.trigger), [.singleTap, .longTap])
    }

    func testTheContextStartsOnAWholeCharacter() throws {
        let text = "x😀" + String(repeating: "a", count: 199)
        let caret = (text as NSString).length
        let window = try XCTUnwrap(CaretContext.window(of: text, caret: caret))
        XCTAssertEqual(window.text, String(repeating: "a", count: 199), "200 units back lands inside the emoji: start after it")
        XCTAssertEqual(window.start, 3)
        XCTAssertEqual(window.caret, caret)
        XCTAssertEqual(CaretContext.window(of: "Eu vou", caret: 6), CaretContext(text: "Eu vou", start: 0))
        XCTAssertEqual(CaretContext.window(of: "Eu vou", caret: 3), CaretContext(text: "Eu ", start: 0))
        XCTAssertNil(CaretContext.window(of: "Eu", caret: 5))
        XCTAssertEqual(CaretContext.trimmed("\u{FFFD}bom", start: 10), CaretContext(text: "bom", start: 11),
                       "half an emoji read from the app goes")
    }

    func testTheWordAsTypedShowsBetweenQuotes() {
        XCTAssertEqual(Suggestion.label(for: "fac ", replacing: "fac"), "\u{201C}fac\u{201D}")
        XCTAssertEqual(Suggestion.label(for: "faculdade ", replacing: "fac"), "faculdade")
        XCTAssertEqual(Suggestion.label(for: "Eu ", replacing: ""), "Eu", "a prediction after a space")
        let context = CaretContext(text: "Eu vou na fac", start: 40)
        let suggestion = Suggestion(text: "faculdade ", range: NSRange(location: 10, length: 3), context: context.text)
        XCTAssertEqual(suggestion.label, "faculdade")
        XCTAssertEqual(suggestion.target(in: context), NSRange(location: 50, length: 3))
    }

    func testOnlyWordsThatSaySomethingAndNoRepeats() {
        let range = NSRange(location: 10, length: 3)
        let results = ["fac ", " ", "faculdade ", "faculdade ", "faca ", "face "].map {
            NSTextCheckingResult.replacementCheckingResult(range: range, replacementString: $0)
        }
        let list = Suggestion.list(results, context: "Eu vou na fac", count: 3)
        XCTAssertEqual(list.map(\.label), ["\u{201C}fac\u{201D}", "faculdade", "faca"])
    }

    func testWritingASuggestionNeverWritesInTheWrongPlace() {
        let word = NSRange(location: 10, length: 3)
        func outcome(selected: Bool, replaced: Bool, after: NSRange?, target: NSRange = word) -> TypingSuggestions.Outcome {
            TypingSuggestions.outcome(target: target, text: "faculdade ", selected: selected, replaced: replaced,
                                      selectionAfter: after, caretBefore: 13, typedLength: 3)
        }
        XCTAssertEqual(outcome(selected: true, replaced: true, after: NSRange(location: 20, length: 0)), .done)
        XCTAssertEqual(outcome(selected: true, replaced: true, after: word), .typeOverSelection,
                       "the app said yes but kept the word selected (Chrome): type over it")
        XCTAssertEqual(outcome(selected: true, replaced: false, after: word), .typeOverSelection)
        XCTAssertEqual(outcome(selected: false, replaced: false, after: NSRange(location: 13, length: 0)), .deleteThenType(3),
                       "the word could not be selected: delete it with the keyboard")
        XCTAssertEqual(outcome(selected: false, replaced: false, after: NSRange(location: 5, length: 0)), .leave,
                       "the caret moved: leave the field alone")
        XCTAssertEqual(outcome(selected: true, replaced: true, after: nil), .done, "the app does not say: trust it")
        let atCaret = NSRange(location: 13, length: 0)
        XCTAssertEqual(outcome(selected: true, replaced: false, after: atCaret, target: atCaret), .typeOverSelection,
                       "a prediction after a space goes where the caret is")
    }

    func testTheEmojiYouUseComeFirst() {
        XCTAssertEqual(EmojiPalette.recents(adding: "🔥", to: ["😂", "🔥"]), ["🔥", "😂"])
        let full = (0..<20).map { String(UnicodeScalar(0x1F600 + $0)!) }
        XCTAssertEqual(EmojiPalette.recents(adding: "❤️", to: full).count, EmojiPalette.maxRecents)
        let strip = EmojiPalette.strip(recents: ["🫠"] + [EmojiPalette.common[3]])
        XCTAssertEqual(Array(strip.prefix(2)), ["🫠", EmojiPalette.common[3]])
        XCTAssertEqual(strip.count, EmojiPalette.common.count + 1, "a recent one is not shown twice")
    }

    func testTypingStepsAsideExceptInAnAppTheBarHasButtonsFor() {
        XCTAssertTrue(TouchBarController.stepsAside(appUsesOwnTouchBar: false, typing: true, barHasButtonsForApp: false),
                      "typing in an app without buttons of its own: make way for the suggestions")
        XCTAssertFalse(TouchBarController.stepsAside(appUsesOwnTouchBar: false, typing: true, barHasButtonsForApp: true),
                       "typing in Word with B I U on the bar: the bar stays")
        XCTAssertFalse(TouchBarController.stepsAside(appUsesOwnTouchBar: false, typing: false, barHasButtonsForApp: false))
        XCTAssertTrue(TouchBarController.stepsAside(appUsesOwnTouchBar: true, typing: false, barHasButtonsForApp: true),
                      "an app set to use its own Touch Bar always gets it")
    }

    func testMatchAppIdIsSearchedAnywhereInTheBundleIdentifier() {
        XCTAssertTrue(TouchBarController.appId("com.apple.FinalCut", matches: "FinalCut"))
        XCTAssertTrue(TouchBarController.appId("com.apple.FinalCutTrial", matches: #"com\.apple\.FinalCut"#))
        XCTAssertTrue(TouchBarController.appId("com.blackmagic-design.DaVinciResolve", matches: "FinalCut|DaVinciResolve"))
        XCTAssertFalse(TouchBarController.appId("com.apple.Safari", matches: "FinalCut"))
        XCTAssertFalse(TouchBarController.appId("com.apple.Safari", matches: "("), "an invalid pattern matches nothing")
        // "Every app but Excel" is not a button of Finder's.
        XCTAssertTrue(TouchBarController.names("com.apple.finder", in: "finder|Mail"))
        XCTAssertFalse(TouchBarController.names("com.apple.finder", in: #"^(?!com\.microsoft\.Excel)"#))
        XCTAssertFalse(TouchBarController.names("com.apple.finder", in: "."))
        XCTAssertFalse(TouchBarController.names("com.apple.finder", in: "Excel"))
    }

    /// A clock for "every app but Excel", or an emoji button for Mail, took the ready-made bars of Finder and Mail away.
    func testWhatCountsAsThePresetsOwnButtons() throws {
        let items = try XCTUnwrap(Data(#"""
        [
          { "type": "timeButton", "matchAppId": "^(?!com\\.microsoft\\.Excel)" },
          { "type": "staticButton", "title": "B", "matchAppId": "com\\.apple\\.mail", "whileTyping": "show" },
          { "type": "staticButton", "title": "Sum", "matchAppId": "Excel" }
        ]
        """#.utf8).barItemDefinitions())
        XCTAssertFalse(TouchBarController.hasButtons(for: "com.apple.finder", in: items))
        XCTAssertTrue(TouchBarController.hasButtons(for: "com.microsoft.Excel", in: items, besidesTyping: true))
        XCTAssertTrue(TouchBarController.hasButtons(for: "com.apple.mail", in: items), "it is there for typing")
        XCTAssertFalse(TouchBarController.hasButtons(for: "com.apple.mail", in: items, besidesTyping: true), "Mail keeps its bar")
    }

    // MARK: Bars for apps

    func testChromeSafariAndFinderHaveABarOfToques() {
        XCTAssertEqual(AppBars.bar(for: "com.google.Chrome")?.name, "browser")
        XCTAssertEqual(AppBars.bar(for: "com.apple.Safari")?.name, "browser")
        XCTAssertEqual(AppBars.bar(for: "com.brave.Browser")?.name, "browser", "browsers built on Chrome read the same way")
        XCTAssertEqual(AppBars.bar(for: "com.apple.finder")?.name, "finder")
        XCTAssertEqual(AppBars.bar(for: "com.apple.mail")?.name, "mail")
        XCTAssertEqual(AppBars.bar(for: "com.apple.Notes")?.name, "notes")
        XCTAssertEqual(AppBars.bar(for: "com.microsoft.VSCode")?.name, "vscode")
        XCTAssertEqual(AppBars.bar(for: "com.apple.iCal")?.name, "calendar")
        XCTAssertEqual(AppBars.bar(for: "com.apple.reminders")?.name, "reminders")
        XCTAssertEqual(AppBars.bar(for: "com.apple.Photos")?.name, "photos")
        XCTAssertEqual(AppBars.bar(for: "md.obsidian")?.name, "obsidian")
        XCTAssertEqual(AppBars.bar(for: "us.zoom.xos")?.name, "zoom")
        XCTAssertEqual(AppBars.bar(for: "com.microsoft.teams2")?.name, "teams")
        XCTAssertEqual(AppBars.bar(for: "com.microsoft.teams")?.name, "teams", "classic Teams")
        XCTAssertNil(AppBars.bar(for: "com.hnc.Discord"), "its shortcuts are not on a page Toque could check")
        XCTAssertNil(AppBars.bar(for: "com.apple.dt.Xcode"))
        XCTAssertNil(AppBars.bar(for: "org.mozilla.firefox"), "no AppleScript for its tabs: it keeps Toque's middle")
    }

    func testTheAppBarGivesWayToThePresetTheTypingBarAndTheMenu() {
        func bar(_ front: String? = "com.google.Chrome", enabled: Bool = true, preset: Bool = false, typing: Bool = false) -> String? {
            TouchBarController.activeAppBar(front: front, enabled: enabled, presetHasButtons: preset, typing: typing)
        }
        XCTAssertEqual(bar(), "browser")
        XCTAssertNil(bar(enabled: false), "turned off in the menu")
        XCTAssertNil(bar(preset: true), "the preset has its own buttons for the app (matchAppId)")
        XCTAssertNil(bar(typing: true), "typing in the address bar: the typing bar")
        XCTAssertNil(bar("com.apple.TextEdit"))
        XCTAssertNil(bar(nil))
        XCTAssertTrue(TouchBarController.givesWayToAppBar(centered: true, appBarUp: true), "the palco waits")
        XCTAssertFalse(TouchBarController.givesWayToAppBar(centered: false, appBarUp: true), "esc and the right side stay")
        XCTAssertFalse(TouchBarController.givesWayToAppBar(centered: true, appBarUp: false))
    }

    func testAppBarButtonsSitInTheMiddleAndAreNotThePresetsOwn() {
        for bar in AppBars.all {
            let items = bar.items()
            XCTAssertFalse(items.isEmpty, bar.name)
            for item in items {
                XCTAssertEqual(item.align, .center, bar.name)
                // With a matchAppId the app would count as one the preset designed, and typing there would no
                // longer make way for Apple's suggestions.
                XCTAssertNil(item.additionalParameters[.matchAppId], bar.name)
            }
        }
        let browser = AppBars.bar(for: "com.apple.Safari")?.items() ?? []
        XCTAssertTrue(browser.contains { if case .browserTabs = $0.type { return true } else { return false } }, "the tabs")
    }

    func testBrowserTabsParseAndWindow() {
        let (titles, current) = BrowserTabs.parse("2\nInbox\nToque\nDocs")
        XCTAssertEqual(titles, ["Inbox", "Toque", "Docs"])
        XCTAssertEqual(current, 1, "AppleScript counts from 1")
        XCTAssertEqual(BrowserTabs.parse("").0, [], "no window")
        XCTAssertEqual(BrowserTabs.parse("9\nOnly").1, 0, "an index past the end stays on a tab")

        XCTAssertEqual(BrowserTabs.window(count: 3, total: 10, current: 0), 0..<3)
        XCTAssertEqual(BrowserTabs.window(count: 3, total: 10, current: 5), 4..<7, "the current tab in the middle")
        XCTAssertEqual(BrowserTabs.window(count: 3, total: 10, current: 9), 7..<10)
        XCTAssertEqual(BrowserTabs.window(count: 3, total: 2, current: 1), 0..<2)
        XCTAssertEqual(BrowserTabs.window(count: 3, total: 0, current: 0), 0..<0)

        XCTAssertEqual(BrowserTabs.short("  Toque  ", limit: 10), "Toque")
        XCTAssertEqual(BrowserTabs.short("Pull requests", limit: 8), "Pull re…")
    }

    func testShortcutKeysAreNeverOnTheKeypad() {
        // On a Brazilian keyboard the keypad's "/" comes first; ⌘/ must be the main one.
        for character in ["/", "-", "r", "[", "]"] {
            if let code = KeyLayout.keyCode(for: character) {
                XCTAssertFalse(KeyLayout.keypad.contains(code), character)
            }
        }
    }

    func testAShortcutCanNameTheCharacterItTypes() throws {
        let json = #"""
        [{ "type": "staticButton", "title": "back", "action": "keyCombo", "key": "[", "modifiers": ["command"] },
         { "type": "staticButton", "title": "old", "action": "keyCombo", "keycode": 33, "modifiers": ["command"] },
         { "type": "staticButton", "title": "run", "actions": [{ "trigger": "singleTap", "action": "keyCombo", "key": "f5" }] }]
        """#
        let items = try JSONDecoder().decode([BarItemDefinition].self, from: Data(json.utf8))
        guard case let .keyCharacter(key, modifiers) = items[0].legacyAction else { return XCTFail("\(items[0].legacyAction)") }
        XCTAssertEqual(key, "[")
        XCTAssertEqual(modifiers, ["command"])
        guard case let .keyCombo(keycode, _) = items[1].legacyAction else { return XCTFail("a keycode still works") }
        XCTAssertEqual(keycode, 33)
        guard case let .keyCharacter(run, none)? = items[2].actions.first?.value else { return XCTFail("in actions too") }
        XCTAssertEqual(run, "f5")
        XCTAssertEqual(none, [])

        XCTAssertEqual(KeyLayout.usKeyCodes["["], 33)
        XCTAssertEqual(KeyLayout.usKeyCodes["f5"], 96)
        XCTAssertEqual(KeyLayout.usKeyCodes["return"], 36)
    }

    func testBrowserTabsDecode() throws {
        let json = #"[{ "type": "browserTabs", "count": 4 }, { "type": "browserTabs" }]"#
        let items = try JSONDecoder().decode([BarItemDefinition].self, from: Data(json.utf8))
        guard case let .browserTabs(count) = items[0].type, case let .browserTabs(fallback) = items[1].type else {
            return XCTFail("decoded as \(items.map(\.type))")
        }
        XCTAssertEqual(count, 4)
        XCTAssertEqual(fallback, 3)
    }

    func testTheBrowserIsAskedOnlyWhileItsTabsAreOnTheBar() {
        let item = TabsBarItem(identifier: NSTouchBarItem.Identifier("test.browserTabs"), count: 3)
        var moves: [Bool] = []
        (item.view as? PlacementView).map { room in
            let earlier = room.moved
            room.moved = { moves.append($0); earlier?($0) }
        }
        XCTAssertFalse(BrowserTabs.anyOnBar([item]), "made, not on the bar yet")

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 30), styleMask: [.borderless],
                              backing: .buffered, defer: true)
        window.contentView?.addSubview(item.view)
        XCTAssertTrue(BrowserTabs.anyOnBar([item]))

        item.view.removeFromSuperview()
        XCTAssertFalse(BrowserTabs.anyOnBar([item]), "typing, or another app's bar")
        XCTAssertEqual(moves, [true, false])
    }

    func testASlowBrowserNeverHoldsTheAppleScriptQueue() {
        for family in [BrowserTabs.Family.chromium, .safari] {
            let read = BrowserTabs.readSource(browser: "com.example.browser", family: family)
            let choose = BrowserTabs.chooseSource(browser: "com.example.browser", family: family, index: 1)
            for source in [read, choose] {
                XCTAssertTrue(source.contains("with timeout of \(BrowserTabs.patience) seconds"), source)
                XCTAssertTrue(source.contains("end timeout"), source)
                XCTAssertTrue(source.contains(#"tell application id "com.example.browser""#), source)
            }
            XCTAssertTrue(choose.contains("tab 2") || choose.contains("to 2"), "tabs are 1-based in AppleScript: \(choose)")
        }
        XCTAssertLessThanOrEqual(BrowserTabs.patience, 5)
        XCTAssertEqual(BrowserTabs.tooSlow, -1712)
    }

    func testEveryAppBarHasRoomAndOnlyKnownIcons() {
        let names = AppBars.all.map(\.name)
        XCTAssertEqual(Set(names).count, names.count, "one bar per name, for toque://app?name=")
        for bar in AppBars.all {
            let items = bar.items()
            XCTAssertFalse(items.isEmpty, bar.name)
            XCTAssertLessThanOrEqual(items.count, 10, "\(bar.name): more buttons than fit beside esc and the right side")
        }
        for icon in ["rotate-ccw", "wand", "crop", "circle-check", "indent", "outdent", "list-plus",
                     "screen-share", "hand", "record", "phone-off", "graph", "copy", "eye-off", "group", "bold",
                     "row-above", "row-below", "column-left", "column-right", "sort", "filter", "target", "mini-player"] {
            XCTAssertTrue(IconLibrary.all.contains { $0.name == icon }, "\(icon) is in the icon library")
        }
        let keynoteComment = AppBars.all.first { $0.name == "keynote" }?.items().last
        XCTAssertEqual(keynoteComment?.text(.label), L10n.tr("Comment"), "the speech bubble is said as Comment, not Message")
        XCTAssertEqual(KeyLayout.usKeyCodes["left"], 123, "⌘← in Calendar")
        XCTAssertEqual(KeyLayout.usKeyCodes["delete"], 51, "the Delete key in Photos, which asks first")
    }

    /// Taps every button of every app bar through the closure a real tap runs, with the keys collected
    /// instead of pressed: each sends one shortcut, on a key that types its character on this Mac's layout
    /// (US on CI, ABNT2 on a Brazilian Mac), and no two buttons of a bar send the same one.
    func testEveryAppBarButtonSendsItsOwnShortcutOnThisLayout() {
        var sent: [GenericKeyCombo] = []
        GenericKeyCombo.recorder = { sent.append($0) }
        defer { GenericKeyCombo.recorder = nil }
        let named: Set<String> = ["return", "tab", "space", "delete", "esc", "left", "right", "up", "down", "pageup", "pagedown"]
        var count = 0
        for bar in AppBars.all {
            var seen: [String: Int] = [:]
            for (index, item) in bar.items().enumerated() {
                let taps = item.actions.compactMap { action -> (() -> Void)? in
                    if case let .custom(closure) = action.value, action.trigger == .singleTap { return closure }
                    return nil
                }
                guard let tap = taps.first else {
                    if case .browserTabs = item.type { continue }
                    // Media keys go to whatever plays, not to the front app: not pressed here.
                    if item.actions.contains(where: { if case .hidKey = $0.value { return true }; return false }) { continue }
                    XCTFail("\(bar.name) #\(index) has no tap"); continue
                }
                sent.removeAll()
                tap()
                count += 1
                XCTAssertEqual(sent.count, 1, "\(bar.name) #\(index) sends one shortcut")
                guard let combo = sent.first else { continue }
                XCTAssertTrue(combo.modifiers.allSatisfy { ["command", "shift", "option", "control"].contains($0) }, "\(bar.name) #\(index)")
                if let character = combo.character, !named.contains(character), character.count == 1 {
                    let typed = KeyLayout.character(typedBy: combo.keyCode)
                    // A dead key (` on ABNT2) types nothing alone: then the US key is pressed.
                    if let typed, typed != character {
                        XCTAssertNil(KeyLayout.keyCode(for: character), "\(bar.name) #\(index): \(character) has a key of its own")
                    }
                }
                let key = "\(combo.modifiers.sorted())\(combo.keyCode)"
                if let other = seen[key] { XCTFail("\(bar.name): #\(other) and #\(index) send the same shortcut") }
                seen[key] = index
            }
        }
        XCTAssertGreaterThan(count, 80, "every app bar button was tapped")
    }

    func testOnlyABurstOfKeysMeansTyping() {
        XCTAssertFalse(TypingWatcher.burstMeansTyping(keysInLastSecond: 1), "a shortcut")
        XCTAssertFalse(TypingWatcher.burstMeansTyping(keysInLastSecond: 2))
        XCTAssertTrue(TypingWatcher.burstMeansTyping(keysInLastSecond: 3))
    }
}

/// `"holding"`: the bar's layer for a held modifier key (MTMR #131).
final class ModifierLayerTests: XCTestCase {
    func testTheKeyIsSpelledAsInTheActionsWithTheUsualShortNames() {
        XCTAssertEqual(ModifierLayer.canonical("option"), "option")
        XCTAssertEqual(ModifierLayer.canonical("alternate"), "option", "the actions' other name for ⌥")
        XCTAssertEqual(ModifierLayer.canonical(" Alt "), "option")
        XCTAssertEqual(ModifierLayer.canonical("cmd"), "command")
        XCTAssertEqual(ModifierLayer.canonical("ctrl"), "control")
        XCTAssertEqual(ModifierLayer.canonical("keep"), "keep")
        XCTAssertNil(ModifierLayer.canonical("fn"), "fn belongs to the system's own F-keys")
        XCTAssertNil(ModifierLayer.canonical("hyper"))
        XCTAssertNil(ModifierLayer.canonical(nil))
    }

    func testOnlyOneModifierHeldAloneAsksForItsLayer() {
        let watched: Set<String> = ["option", "command"]
        XCTAssertEqual(ModifierLayer.layer(for: .option, watched: watched), "option")
        XCTAssertEqual(ModifierLayer.layer(for: [.command, .capsLock], watched: watched), "command", "Caps Lock is no modifier here")
        XCTAssertNil(ModifierLayer.layer(for: [.command, .shift], watched: watched), "⌘⇧ on the way to ⌘⇧4")
        XCTAssertNil(ModifierLayer.layer(for: .control, watched: watched), "a key the preset has no layer for")
        XCTAssertNil(ModifierLayer.layer(for: [], watched: watched))
    }

    func testAQuickShortcutOrAKeyPressedUnderTheHoldNeverBringsTheLayer() {
        XCTAssertFalse(ModifierLayer.layerUp(heldFor: 0.12, used: false), "⌘C: ⌘ is let go before the moment passes")
        XCTAssertTrue(ModifierLayer.layerUp(heldFor: ModifierLayer.delay, used: false))
        XCTAssertFalse(ModifierLayer.layerUp(heldFor: 2, used: true), "⇧ held to type capitals")
    }

    func testTheLayerTakesTheBarAndKeepStaysInEveryLayer() {
        XCTAssertTrue(ModifierLayer.shows(holding: nil, layer: nil))
        XCTAssertFalse(ModifierLayer.shows(holding: nil, layer: "option"), "the normal bar gives way to the layer")
        XCTAssertTrue(ModifierLayer.shows(holding: "alt", layer: "option"))
        XCTAssertFalse(ModifierLayer.shows(holding: "option", layer: nil))
        XCTAssertFalse(ModifierLayer.shows(holding: "option", layer: "command"))
        XCTAssertTrue(ModifierLayer.shows(holding: "keep", layer: nil))
        XCTAssertTrue(ModifierLayer.shows(holding: "keep", layer: "shift"))
        XCTAssertTrue(ModifierLayer.shows(holding: "typo", layer: nil), "an unknown key leaves the item in the normal bar")
    }

    func testThePresetSaysWhichKeysToWatch() throws {
        let json = #"""
        [{"type": "escape", "holding": "keep"}, {"type": "staticButton", "title": "A"},
         {"type": "staticButton", "title": "B", "holding": "option"}, {"type": "staticButton", "title": "C", "holding": "cmd"},
         {"type": "staticButton", "title": "D", "holding": "nonsense"}]
        """#
        let items = try JSONDecoder().decode([BarItemDefinition].self, from: Data(json.utf8))
        XCTAssertEqual(TouchBarController.layers(in: items), ["option", "command"])
        XCTAssertEqual(TouchBarController.layers(in: Array(items.prefix(2))), [], "no layer: nothing is watched")
    }

    func testTheEditorOffersTheKeysAndNamesTheLayerByItsSymbol() throws {
        let field = try XCTUnwrap(ItemCatalog.commonFields.first { $0.key == "holding" })
        guard case let .choice(values) = field.kind else { return XCTFail("\(field.kind)") }
        XCTAssertEqual(values, ["option", "command", "control", "shift", "keep"])
        let item = PresetItem(json: JSONObject(pairs: [("type", .string("staticButton")), ("holding", .string("alternate"))]))
        XCTAssertEqual(item.holdingSymbol, "⌥")
        XCTAssertNil(PresetItem(json: JSONObject(pairs: [("type", .string("staticButton")), ("holding", .string("keep"))])).holdingSymbol)
    }
}

final class ExamplePresetTests: XCTestCase {
    /// Every preset in examples/presets loads as a bar: a typo there is what someone copies first.
    func testEveryExamplePresetLoads() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("examples/presets")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        XCTAssertGreaterThanOrEqual(files.count, 10)
        for file in files {
            XCTAssertNoThrow(try JSONDecoder().decode([BarItemDefinition].self, from: Data(contentsOf: file)), file.lastPathComponent)
        }
        let everyday = try JSONDecoder().decode([BarItemDefinition].self,
                                                from: Data(contentsOf: folder.appendingPathComponent("everyday.json")))
        XCTAssertEqual(TouchBarController.layers(in: everyday), ["option"], "the example of a layer while holding ⌥")
    }
}

/// `"type": "space"` (MTMR #69): a gap that keeps a button from its neighbours.
final class SpaceItemTests: XCTestCase {
    func testASpaceIsSixteenPointsUnlessTheWidthSaysOtherwise() throws {
        let items = try JSONDecoder().decode([BarItemDefinition].self, from: Data(#"[{"type": "space"}, {"type": "space", "width": 40}]"#.utf8))
        guard case .space = items[0].type, case .space = items[1].type else { return XCTFail("\(items.map(\.type))") }

        let plain = SpaceBarItem(identifier: .init("space-test"))
        plain.view.layoutSubtreeIfNeeded()
        XCTAssertEqual(plain.view.fittingSize.width, SpaceBarItem.defaultWidth)

        let wide = SpaceBarItem(identifier: .init("space-test-wide"))
        wide.setWidth(value: 40)
        wide.view.layoutSubtreeIfNeeded()
        XCTAssertEqual(wide.view.fittingSize.width, 40, "the preset's width wins over the default, without a conflict")
        XCTAssertFalse(wide.view.isAccessibilityElement(), "VoiceOver skips the gap")
    }
}
