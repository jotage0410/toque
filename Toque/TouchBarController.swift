//
//  TouchBar.swift
//  Toque
//
//  Created by Anton Palgunov on 18/03/2018.
//  Copyright © 2018 Anton Palgunov. All rights reserved.
//

import Cocoa
import Combine

struct ExactItem {
    let identifier: NSTouchBarItem.Identifier
    let presetItem: BarItemDefinition
}

let appSupportDirectory = NSSearchPathForDirectoriesInDomains(.applicationSupportDirectory, .userDomainMask, true).first!.appending("/Toque")
let standardConfigPath = appSupportDirectory.appending("/items.json")

extension ItemType {
    var identifierBase: String {
        switch self {
        case .staticButton(title: _):
            return "io.github.jotage0410.toque.staticButton."
        case .appleScriptTitledButton(source: _):
            return "io.github.jotage0410.toque.appleScriptButton."
        case .shellScriptTitledButton(source: _):
            return "io.github.jotage0410.toque.shellScriptButton."
        case .timeButton(formatTemplate: _, timeZone: _, locale: _):
            return "io.github.jotage0410.toque.timeButton."
        case .battery:
            return "io.github.jotage0410.toque.battery."
        case .cpu(refreshInterval: _):
            return "io.github.jotage0410.toque.cpu."
        case .codexToday(refreshInterval: _):
            return "io.github.jotage0410.toque.codexToday."
        case .codexQuota(refreshInterval: _):
            return "io.github.jotage0410.toque.codexQuota."
        case .dock(autoResize: _, filter: _):
            return "io.github.jotage0410.toque.dock"
        case .volume:
            return "io.github.jotage0410.toque.volume"
        case .brightness(refreshInterval: _):
            return "io.github.jotage0410.toque.brightness"
        case .keyboardBrightness(refreshInterval: _):
            return "io.github.jotage0410.toque.keyboardBrightness"
        case .weather(interval: _, units: _, api_key: _, icon_type: _):
            return "io.github.jotage0410.toque.weather"
        case .yandexWeather(interval: _):
            return "io.github.jotage0410.toque.yandexWeather"
        case .currency(interval: _, from: _, to: _, full: _):
            return "io.github.jotage0410.toque.currency"
        case .inputsource:
            return "io.github.jotage0410.toque.inputsource."
        case .music(interval: _):
            return "io.github.jotage0410.toque.music."
        case .group(items: _, showsIcon: _):
            return "io.github.jotage0410.toque.groupBar."
        case .nightShift:
            return "io.github.jotage0410.toque.nightShift."
        case .dnd:
            return "io.github.jotage0410.toque.dnd."
        case .pomodoro(interval: _):
            return PomodoroBarItem.identifier
        case .network(flip: _):
            return NetworkBarItem.identifier
        case .darkMode:
            return DarkModeBarItem.identifier
        case .sidecar(deviceName: _):
            return "io.github.jotage0410.toque.sidecar."
        case .eject(volumes: _):
            return "io.github.jotage0410.toque.eject."
        case .bluetoothBattery(device: _):
            return "io.github.jotage0410.toque.bluetoothBattery."
        case .airpodsBattery(device: _):
            return "io.github.jotage0410.toque.airpodsBattery."
        case .swipe(direction: _, fingers: _, minOffset: _, sourceApple: _, sourceBash: _):
            return "io.github.jotage0410.toque.swipe."
        case .upnext(from: _, to: _, maxToShow: _, autoResize: _):
            return "com.connorgmeehan.mtmrup.next."
        case .theme:
            return "io.github.jotage0410.toque.theme."
        case .volumeCord:
            return "io.github.jotage0410.toque.volumeCord."
        case .space:
            return "io.github.jotage0410.toque.space."
        case .palco:
            return "io.github.jotage0410.toque.palco."
        case .channel:
            return "io.github.jotage0410.toque.channel."
        case .claudeCode:
            return "io.github.jotage0410.toque.claudeCode."
        case .askClaude:
            return "io.github.jotage0410.toque.askClaude."
        case .httpJson:
            return "io.github.jotage0410.toque.httpJson."
        case .suggestions:
            return "io.github.jotage0410.toque.suggestions."
        case .browserTabs:
            return "io.github.jotage0410.toque.browserTabs."
        }
    }
}

extension NSTouchBarItem.Identifier {
    static let controlStripItem = NSTouchBarItem.Identifier("io.github.jotage0410.toque.controlStrip")
}

class TouchBarController: NSObject, NSTouchBarDelegate {
    static let shared = TouchBarController()

    var touchBar: NSTouchBar!

    fileprivate var lastPresetPath = ""
    let layoutChanges = PassthroughSubject<Void, Never>()
    private(set) var appliedRevision: PresetRevision?
    private(set) var isReloadPending = false
    private(set) var generation = 0
    private var sourceIdentifiers: [NSTouchBarItem.Identifier] = []
    /// The emoji button and the suggestions Toque adds while you type, when the preset does not place its own.
    private var typingAutoIdentifiers: [NSTouchBarItem.Identifier] = []
    /// The preset places its own typing items (suggestions, emoji, or items with "whileTyping": "show").
    private var typingDesigned = false
    /// The buttons of Toque's bars for apps (AppBarItems.swift), with the bar each belongs to.
    private var appAutoIdentifiers: [NSTouchBarItem.Identifier] = []
    private var appBarOf: [NSTouchBarItem.Identifier: String] = [:]
    /// Items put away while you type (the palco, say), to come back as they were instead of starting over.
    private var parkedItems: [NSTouchBarItem.Identifier: NSTouchBarItem] = [:]
    private var presentedGroups: [GroupBarItem] = []
    var presentedGroupPath: [Int] { presentedGroups.last?.sourcePath ?? [] }
    var presetURL: URL { URL(fileURLWithPath: lastPresetPath) }
    var jsonItems: [BarItemDefinition] = []
    var itemDefinitions: [NSTouchBarItem.Identifier: BarItemDefinition] = [:]
    var items: [NSTouchBarItem.Identifier: NSTouchBarItem] = [:]
    var leftIdentifiers: [NSTouchBarItem.Identifier] = []
    var centerIdentifiers: [NSTouchBarItem.Identifier] = []
    var rightIdentifiers: [NSTouchBarItem.Identifier] = []
    var basicViewIdentifier = NSTouchBarItem.Identifier("io.github.jotage0410.toque.scrollView.".appending(UUID().uuidString))
    var basicView: BasicView?
    var swipeItems: [SwipeItem] = []
    private var isTouchBarPresented = false
    /// From the preset's "theme" item; the default theme changes nothing.
    private(set) var theme = Theme()
    /// After every preset load: AppDelegate re-watches the theme file and rebuilds the Theme menu.
    let themeChanges = PassthroughSubject<Void, Never>()

    var blacklistAppIdentifiers: [String] = []
    var frontmostApplicationIdentifier: String? {
        return NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }

    private override init() {
        super.init()
        SupportedTypesHolder.sharedInstance.register(typename: "exitTouchbar") { [weak self] _ in
            makeIconButton("close", fallbackTitle: "exit",
                           action: Action(trigger: .singleTap, value: .custom(closure: { self?.exitTouchBar() })),
                           parameters: [.role: .text("simbolo")])
        }

        SupportedTypesHolder.sharedInstance.register(typename: "emoji") { _ in Self.emojiButton() }

        SupportedTypesHolder.sharedInstance.register(typename: "close") { [weak self] _ in
            makeIconButton("close", fallback: NSImage(named: NSImage.stopProgressFreestandingTemplateName),
                           action: Action(trigger: .singleTap, value: .custom(closure: {
                               guard let `self` = self else { return }
                               self.reloadPreset(path: self.lastPresetPath)
                           })),
                           parameters: [.width: .width(30), .role: .text("fechar")])
        }

        blacklistAppIdentifiers = AppSettings.blacklistedAppIds
        TypingWatcher.shared.onChange = { [weak self] in self?.updateActiveApp() }
        ModifierLayer.shared.onChange = { [weak self] in self?.updateActiveApp() }
        TypingWatcher.shared.frontmostChanged()

        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(activeApplicationChanged), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(activeApplicationChanged), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(activeApplicationChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)

        reloadStandardConfig()
    }

    func createAndUpdatePreset(newJsonItems: [BarItemDefinition]) {
        if let oldBar = self.touchBar {
            if BarOutput.current == .touchBar { minimizeSystemModal(oldBar) }
            isTouchBarPresented = false
        }
        touchBar = NSTouchBar()
        releasePresentedGroup()
        basicView = nil
        items.removeAll()
        swipeItems.removeAll()
        jsonItems = newJsonItems
        itemDefinitions = [:]
        sourceIdentifiers.removeAll()
        leftIdentifiers.removeAll()
        centerIdentifiers.removeAll()
        rightIdentifiers.removeAll()
        typingAutoIdentifiers.removeAll()
        appAutoIdentifiers.removeAll()
        appBarOf.removeAll()
        parkedItems.removeAll()

        loadItemDefinitions(jsonItems: jsonItems)
        
        updateActiveApp()
        layoutChanges.send()
    }
    
    func didItemsChange(prevItems: [NSTouchBarItem.Identifier: NSTouchBarItem], prevSwipeItems: [SwipeItem]) -> Bool {
        let previousItemIdentifiers = Set(prevItems.keys)
        let currentItemIdentifiers = Set(items.keys)
        let previousSwipeIdentifiers = Set(prevSwipeItems.map { $0.identifier })
        let currentSwipeIdentifiers = Set(swipeItems.map { $0.identifier })

        return previousItemIdentifiers != currentItemIdentifiers || previousSwipeIdentifiers != currentSwipeIdentifiers
    }
    
    @discardableResult
    func prepareTouchBar() -> Bool {
        let prevItems = items
        let prevSwipeItems = swipeItems

        createItems()

        let changed = didItemsChange(prevItems: prevItems, prevSwipeItems: prevSwipeItems)

        if !changed {
            // Keep timer-backed items alive while the existing BasicView owns
            // their views. Replacing them here freezes dynamic widgets.
            items = prevItems
            swipeItems = prevSwipeItems
            return false
        }
        
        let centerItems = centerIdentifiers.compactMap({ (identifier) -> NSTouchBarItem? in
            items[identifier]
        })

        let centerScrollArea = NSTouchBarItem.Identifier("io.github.jotage0410.toque.scrollArea.".appending(UUID().uuidString))
        let scrollArea = ScrollViewItem(identifier: centerScrollArea, items: centerItems)
        
        basicViewIdentifier = NSTouchBarItem.Identifier("io.github.jotage0410.toque.scrollView.".appending(UUID().uuidString))

        releasePresentedGroup()
        touchBar.delegate = self
        touchBar.defaultItemIdentifiers = [basicViewIdentifier]

        let leftItems = leftIdentifiers.compactMap({ (identifier) -> NSTouchBarItem? in
            items[identifier]
        })
        let rightItems = rightIdentifiers.compactMap({ (identifier) -> NSTouchBarItem? in
            items[identifier]
        })

        let usesBalancedLayout = centerIdentifiers.contains { identifier in
            guard let definition = itemDefinitions[identifier] else { return false }
            if case .codexToday = definition.type { return true }
            return false
        }
        if usesBalancedLayout {
            basicView = BasicView(
                identifier: basicViewIdentifier,
                leftItems: leftItems,
                centerItem: scrollArea,
                rightItems: rightItems,
                swipeItems: swipeItems
            )
        } else if centerItems.count == 1, let wide = centerItems.first, wide is VolumeCordBarItem || wide is PalcoBarItem {
            // The cord and the palco span the whole free middle, so they replace the scroller instead of sitting inside it.
            basicView = BasicView(identifier: basicViewIdentifier, items: leftItems + [wide] + rightItems, swipeItems: swipeItems)
        } else if centerItems.contains(where: { $0 is FillsMiddle }) {
            // The suggestions (or the browser's tabs) share the free middle like the stock bar, with the buttons
            // beside them at their own size.
            for item in centerItems where !(item is FillsMiddle) {
                item.view?.setContentHuggingPriority(.defaultHigh, for: .horizontal)
            }
            basicView = BasicView(identifier: basicViewIdentifier, items: leftItems + centerItems + rightItems, swipeItems: swipeItems)
            // The bar takes its fitting width, which is the words' width: ask for the whole panel, so the right
            // items sit on the edge and the words spread out. It gives way when the panel has less room.
            let panel = MTMRMainTouchBarSize()
            if BarOutput.current == .touchBar, panel.width > 0, let view = basicView?.view {
                let fill = view.widthAnchor.constraint(equalToConstant: panel.width)
                fill.priority = NSLayoutConstraint.Priority(500)
                fill.isActive = true
                // The room goes to the words (they hug least), not to a gap after the right items.
                (view as? NSStackView)?.distribution = .fill
            }
        } else {
            basicView = BasicView(identifier: basicViewIdentifier, items: leftItems + [scrollArea] + rightItems, swipeItems: swipeItems)
        }
        basicView?.legacyGesturesEnabled = AppSettings.multitouchGestures
        if let view = basicView?.view { theme.applyBarBackground(to: view) }
        return true
    }

    @objc func activeApplicationChanged(_ note: Notification) {
        if note.name == NSWorkspace.didActivateApplicationNotification { TypingWatcher.shared.frontmostChanged() }
        updateActiveApp()
    }

    /// The front app keeps its own Touch Bar (the per-app list), or a text field of it has the focus and the
    /// "While typing" menu says Apple's suggestions.
    var stepsAside: Bool {
        Self.stepsAside(
            appUsesOwnTouchBar: frontmostApplicationIdentifier.map(blacklistAppIdentifiers.contains) ?? false,
            typing: TypingWatcher.shared.stepsAsideForTyping,
            barHasButtonsForApp: barHasButtonsForFrontmostApp
        )
    }

    /// Toque's own typing bar is up: suggestions and emoji in the theme.
    var showsTypingBar: Bool { TypingWatcher.shared.showsTypingBar }

    /// Typing makes way for Apple's suggestions, except in an app the bar has its own buttons for: those
    /// buttons are for the moment you type (B I U in Word) or are shortcuts that only look like typing
    /// (J K L in a video editor).
    static func stepsAside(appUsesOwnTouchBar: Bool, typing: Bool, barHasButtonsForApp: Bool) -> Bool {
        if appUsesOwnTouchBar { return true }
        return typing && !barHasButtonsForApp
    }

    /// Whether some item of the bar is meant only for the front app (its `matchAppId` names it).
    private var barHasButtonsForFrontmostApp: Bool {
        guard let frontApp = frontmostApplicationIdentifier else { return false }
        return Self.hasButtons(for: frontApp, in: Array(itemDefinitions.values))
    }

    /// `besidesTyping`: leave out what shows only while typing. Those are no reason to give up the app's
    /// ready-made bar, which is for the moments of not typing.
    static func hasButtons(for frontApp: String, in items: [BarItemDefinition], besidesTyping: Bool = false) -> Bool {
        items.contains { definition in
            guard case let .matchAppId(pattern)? = definition.additionalParameters[.matchAppId] else { return false }
            if besidesTyping && placesTypingItem(definition) { return false }
            return names(frontApp, in: pattern)
        }
    }

    /// Whether a pattern is about this app. "Every app but Excel" (`^(?!com\.microsoft\.Excel)`) matches Finder,
    /// but it matches an app that does not exist too: it is not a button of Finder's.
    static func names(_ frontApp: String, in pattern: String) -> Bool {
        appId(frontApp, matches: pattern) && !appId("no.such.application", matches: pattern)
    }

    /// `matchAppId` is a regular expression searched anywhere in the bundle identifier.
    static func appId(_ appId: String, matches pattern: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        return regex.firstMatch(in: appId, range: NSRange(appId.startIndex..., in: appId)) != nil
    }

    func updateActiveApp() {
        if TypingWatcher.shared.previewing && TypingWatcher.shared.textElement == nil {
            TypingSuggestions.shared.showExamples()
        } else {
            TypingSuggestions.shared.follow(showsTypingBar ? TypingWatcher.shared.textElement : nil)
        }
        if stepsAside {
            if isTouchBarPresented {
                dismissTouchBar()
            }
        } else {
            let layoutChanged = prepareTouchBar()
            if touchBarContainsAnyItems() {
                if layoutChanged || !isTouchBarPresented {
                    presentTouchBar()
                }
            } else if isTouchBarPresented {
                dismissTouchBar()
            }
        }
    }
    
    func touchBarContainsAnyItems() -> Bool {
        return items.count != 0 || swipeItems.count != 0
    }

    func reloadStandardConfig() {
        let presetPath = standardConfigPath
        if !FileManager.default.fileExists(atPath: presetPath),
            let defaultPreset = Bundle.main.path(forResource: "defaultPreset", ofType: "json") {
            try? FileManager.default.createDirectory(atPath: appSupportDirectory, withIntermediateDirectories: true, attributes: nil)
            try? FileManager.default.copyItem(atPath: defaultPreset, toPath: presetPath)
        }

        reloadPreset(path: presetPath)
    }

    private var pendingReload: DispatchWorkItem?

    /// Coalesces reload requests that arrive in a burst. One save from the customizer produces several
    /// file-watcher events (write, truncate) plus its own explicit reload; without this the system-modal
    /// Touch Bar was rebuilt two or three times per save. Must be called on the main queue.
    func scheduleReload(path: String) {
        enqueueReload(path: path, after: 0.15)
    }

    private func enqueueReload(path: String, after delay: TimeInterval) {
        pendingReload?.cancel()
        if !isReloadPending {
            isReloadPending = true
            appliedRevision = nil
            layoutChanges.send()
        }
        let work = DispatchWorkItem { [weak self] in
            self?.pendingReload = nil
            self?.reloadPreset(path: path)
        }
        pendingReload = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    func reloadPreset(path: String) {
        // Replacing the system-modal Touch Bar while a modal session runs (e.g. an AppleScript
        // "Where is <app>?" dialog surfaced when Toque is activated) crashed AppKit with
        // "NSConcretePointerArray was mutated while being enumerated" in
        // +[NSFunctionRow markActiveFunctionRowsAsDimmed:]. Retry once the modal session has ended.
        if NSApp.modalWindow != nil {
            enqueueReload(path: path, after: 0.5)
            return
        }
        pendingReload?.cancel()
        pendingReload = nil
        isReloadPending = false
        lastPresetPath = path
        let data = path.fileData
        let definitions = data?.barItemDefinitions()
        generation += 1
        appliedRevision = definitions == nil ? nil : data.map { PresetRevision(url: presetURL, data: $0) }
        let reason = data?.presetProblem()
            ?? NSLocalizedString("The preset could not be loaded", bundle: L10n.bundle, comment: "Preset load error")
        createAndUpdatePreset(newJsonItems: definitions ?? [.problem(reason, in: (path as NSString).lastPathComponent)])
    }

    func loadItemDefinitions(jsonItems: [BarItemDefinition]) {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "HH-mm-ss"
        let time = dateFormatter.string(from: Date())
        theme = Theme(definition: jsonItems.first { if case .theme = $0.type { return true } else { return false } })
        TouchBarMotion.palco = theme.motion == "palco"
        Palco.aplicar(theme)
        themeChanges.send()
        TouchBarMotion.style = theme.motion == "elastica" || TouchBarMotion.palco ? .elastica : .standard
        TouchBarMotion.pressedTint = TouchBarMotion.palco ? Palco.mata : theme.barBackground ?? .black
        for item in jsonItems {
            let identifierString = item.type.identifierBase.appending(time + "--" + UUID().uuidString)
            let identifier = NSTouchBarItem.Identifier(identifierString)
            // The theme is not a bar item, but it keeps its place: a position in items.json must be the same
            // position here, since the customizer finds an item on the bar by its index (rootItem(at:)).
            sourceIdentifiers.append(identifier)
            if case .theme = item.type { continue }
            itemDefinitions[identifier] = item
            if item.align == .left {
                leftIdentifiers.append(identifier)
            }
            if item.align == .right {
                rightIdentifiers.append(identifier)
            }
            if item.align == .center {
                centerIdentifiers.append(identifier)
            }
        }
        typingDesigned = jsonItems.contains(where: Self.placesTypingItem)
        ModifierLayer.shared.watched = Self.layers(in: jsonItems)
        if !typingDesigned {
            // While you type, the middle of the bar becomes an emoji button and the suggestions, in the theme.
            let emoji = Self.emojiButton()
            let added = [
                BarItemDefinition(type: emoji.item, actions: emoji.actions, action: emoji.legacyAction, legacyLongAction: emoji.legacyLongAction,
                                  additionalParameters: emoji.parameters.merging([.align: .align(.center)]) { $1 }),
                BarItemDefinition(type: .suggestions(count: 3), actions: [], action: .none, legacyLongAction: .none,
                                  additionalParameters: [.align: .align(.center)]),
            ]
            for definition in added {
                let identifier = NSTouchBarItem.Identifier(definition.type.identifierBase + "typing--" + UUID().uuidString)
                itemDefinitions[identifier] = definition
                centerIdentifiers.append(identifier)
                typingAutoIdentifiers.append(identifier)
            }
        }
        // While one of the apps in AppBars.all is in front, the middle of the bar becomes its buttons, in the theme.
        for bar in AppBars.all {
            for definition in bar.items() {
                let identifier = NSTouchBarItem.Identifier(definition.type.identifierBase + "app-" + bar.name + "--" + UUID().uuidString)
                itemDefinitions[identifier] = definition
                centerIdentifiers.append(identifier)
                appAutoIdentifiers.append(identifier)
                appBarOf[identifier] = bar.name
            }
        }
    }

    /// The app bar Toque draws now, if any (AppBarItems.swift).
    private var activeAppBar: String? {
        if let preview = AppBars.previewing { return preview }
        let front = frontmostApplicationIdentifier
        let presetHasButtons = front.map { Self.hasButtons(for: $0, in: Array(itemDefinitions.values), besidesTyping: true) } ?? false
        return Self.activeAppBar(front: front, enabled: AppSettings.appBars, presetHasButtons: presetHasButtons, typing: showsTypingBar)
    }

    /// The front app has a bar of Toque's, the menu has them on, the preset has no buttons of its own for the app
    /// (`matchAppId`), and the typing bar is not up.
    static func activeAppBar(front: String?, enabled: Bool, presetHasButtons: Bool, typing: Bool) -> String? {
        guard enabled, !presetHasButtons, !typing, let front = front else { return nil }
        return AppBars.bar(for: front)?.name
    }

    /// While an app bar is up it takes the middle of the bar: the preset's middle items wait, its left and right
    /// items stay.
    static func givesWayToAppBar(centered: Bool, appBarUp: Bool) -> Bool {
        appBarUp && centered
    }

    /// The preset says itself what shows while typing: it has suggestions, an emoji button, or an item with
    /// "whileTyping": "show".
    static func placesTypingItem(_ item: BarItemDefinition) -> Bool {
        if case .suggestions = item.type { return true }
        if item.text(.whileTyping) == "show" { return true }
        return item.text(.role) == "emoji"
    }

    /// The typing bar's emoji button (TypingBarItems.swift): the strip in the suggestions, or the Mac's emoji
    /// window on a long press or when there are no suggestions on the bar.
    static func emojiButton() -> (item: ItemType, actions: [Action], legacyAction: LegacyActionType, legacyLongAction: LegacyLongActionType,
                                  parameters: [GeneralParameters.CodingKeys: GeneralParameter]) {
        var button = makeIconButton("emoji", fallbackTitle: "emoji",
                                    action: Action(trigger: .singleTap, value: .custom(closure: { TypingSuggestions.shared.emojiButtonTapped() })),
                                    parameters: [.role: .text("emoji")])
        button.actions.append(Action(trigger: .longTap, value: .custom(closure: { TypingSuggestions.openEmojiWindow() })))
        return button
    }

    /// Whether an item shows, with or without the typing bar up.
    /// - whileTyping "show": only while typing; "hide": never while typing; "keep": always.
    /// - suggestions and the items Toque adds: only while typing.
    /// - the rest: always, except that while typing, in a preset that does not place its own typing items, the
    ///   middle of the bar gives way to Toque's (items meant for the app in front stay: B I U in Word).
    static func showsItem(whileTyping: String?, isSuggestions: Bool, isAutomatic: Bool, centered: Bool,
                          forThisApp: Bool, typing: Bool, designed: Bool) -> Bool {
        if isAutomatic { return typing && !designed }
        switch whileTyping {
        case "show": return typing
        case "hide": return !typing
        case "keep": return true
        default:
            if isSuggestions { return typing }
            guard typing, !designed else { return true }
            return !centered || forThisApp
        }
    }

    /// The modifier keys the preset has a layer for (`"holding"`), which ModifierLayer then watches.
    static func layers(in items: [BarItemDefinition]) -> Set<String> {
        Set(items.compactMap { ModifierLayer.canonical($0.text(.holding)) }.filter { $0 != ModifierLayer.keep })
    }

    func createItems() {
        let previousItems = items
        let previousSwipeItems = Dictionary(uniqueKeysWithValues: swipeItems.map { ($0.identifier, $0) })
        var nextItems: [NSTouchBarItem.Identifier: NSTouchBarItem] = [:]
        var nextSwipeItems: [SwipeItem] = []

        let typing = showsTypingBar
        let appBar = activeAppBar
        let layer = ModifierLayer.shared.current
        for (index, identifier) in (sourceIdentifiers + typingAutoIdentifiers + appAutoIdentifiers).enumerated() {
            guard let definition = itemDefinitions[identifier] else { continue }
            var show = true
            var forThisApp = false
            let typingShows: Bool

            if let bar = appBarOf[identifier] {
                show = true
                typingShows = bar == appBar
            } else {
                if let frontApp = frontmostApplicationIdentifier,
                   case let .matchAppId(regexString)? = definition.additionalParameters[.matchAppId] {
                    show = Self.appId(frontApp, matches: regexString)
                    forThisApp = Self.names(frontApp, in: regexString)
                }

                var isSuggestions = false
                if case .suggestions = definition.type { isSuggestions = true }
                typingShows = Self.showsItem(whileTyping: definition.text(.whileTyping), isSuggestions: isSuggestions,
                                             isAutomatic: typingAutoIdentifiers.contains(identifier), centered: definition.align == .center,
                                             forThisApp: forThisApp, typing: typing, designed: typingDesigned)
                    && !Self.givesWayToAppBar(centered: definition.align == .center, appBarUp: appBar != nil)
            }
            // A held modifier's layer takes the whole bar: the typing and app items give way too.
            let layerShows = ModifierLayer.shows(holding: definition.text(.holding), layer: layer)
            if show && !(typingShows && layerShows) {
                show = false
                if let item = previousItems[identifier] ?? parkedItems[identifier] { parkedItems[identifier] = item }
            }

            if show {
                if let previousItem = previousItems[identifier] ?? parkedItems.removeValue(forKey: identifier) {
                    nextItems[identifier] = previousItem
                    continue
                }

                if let previousSwipeItem = previousSwipeItems[identifier] {
                    nextSwipeItems.append(previousSwipeItem)
                    continue
                }

                let item = createItem(forIdentifier: identifier, definition: definition)
                (item as? GroupBarItem)?.sourcePath = [index]
                if item is SwipeItem {
                    nextSwipeItems.append(item as! SwipeItem)
                } else {
                    nextItems[identifier] = item
                }
            }
        }

        items = nextItems
        swipeItems = nextSwipeItems
        TypingSuggestions.shared.isOnBar = nextItems.values.contains { $0 is SuggestionsBarItem }
    }

    @objc func setupControlStripPresence() {
        guard TouchBarHardware.isPresent else { return }
        DFRSystemModalShowsCloseBoxWhenFrontMost(false)
        let item = NSCustomTouchBarItem(identifier: .controlStripItem)
        item.view = NSButton(image: #imageLiteral(resourceName: "StatusImage"), target: self, action: #selector(controlStripPressed))
        NSTouchBarItem.addSystemTrayItem(item)
        updateControlStripPresence()
    }

    func updateControlStripPresence() {
        guard TouchBarHardware.isPresent else { return }
        // While the bar is on screen the Touch Bar is Apple's again, without Toque's button.
        let showMtmrButtonOnControlStrip = touchBarContainsAnyItems() && BarOutput.current == .touchBar
        DFRElementSetControlStripPresenceForIdentifier(.controlStripItem, showMtmrButtonOnControlStrip)
    }

    /// Toque's button in the Control Strip: the bar comes back, and stays while you keep typing.
    @objc private func controlStripPressed() {
        TypingWatcher.shared.userBroughtBarBack()
        presentTouchBar()
    }

    /// A script just changed the bar (`toque://reload`, `toque://theme`): if the bar stepped aside for
    /// typing, bring it back until the focus moves, so the person (or Claude) sees the change.
    func bringBackAfterChange() {
        guard TypingWatcher.shared.stepsAsideForTyping else { return }
        TypingWatcher.shared.userBroughtBarBack()
        updateActiveApp()
    }

    /// What the bar shows right now: the open group or the main bar.
    private var presentedRoot: NSView? { presentedGroups.last?.contentView ?? basicView?.view }

    @objc private func presentTouchBar() {
        let output = BarOutput.current
        guard output != .none else { return }
        if !isTouchBarPresented, presentedGroups.isEmpty, TouchBarMotion.style == .elastica, let view = basicView?.view {
            TouchBarMotion.enter(view, from: .left)
            TouchBarMotion.announce("entrar", root: view)
        }
        if output == .screen {
            ScreenBarController.shared.show(root: presentedRoot)
        } else if AppSettings.showControlStripState {
            presentSystemModal(touchBar, systemTrayItemIdentifier: .controlStripItem)
        } else {
            presentSystemModal(touchBar, placement: 1, systemTrayItemIdentifier: .controlStripItem)
        }
        isTouchBarPresented = true
        updateControlStripPresence()
        layoutChanges.send()
    }

    func rootItem(at index: Int) -> NSTouchBarItem? {
        guard isTouchBarPresented, sourceIdentifiers.indices.contains(index) else { return nil }
        return items[sourceIdentifiers[index]]
    }

    func presentGroup(_ group: GroupBarItem) {
        var chain = [group]
        while let parent = chain.last?.parentGroup { chain.append(parent) }
        guard let root = chain.last, let index = root.sourcePath.first, rootItem(at: index) === root else { return }
        let previous = presentedGroups.last
        if previous == nil { TouchBarMotion.announce("ida", root: basicView?.view) }
        presentedGroups = chain.reversed()
        group.install(on: touchBar)
        if previous !== group { previous?.releaseHardwareItems() }
        if let view = group.contentView { TouchBarMotion.enter(view, from: .right) }
        // Swapping the identifiers is enough while the bar is up (closeGroup does the same). Presenting the
        // system modal again on every group made the bar flash and stutter.
        if isTouchBarPresented {
            if BarOutput.current == .screen { ScreenBarController.shared.setRoot(group.contentView) }
            layoutChanges.send()
        } else {
            presentTouchBar()
        }
    }

    private func releasePresentedGroup() {
        presentedGroups.last?.releaseHardwareItems()
        presentedGroups.removeAll()
    }

    /// The exit button: in the Elástica theme the symbol pulls the bar in first, then the system bar comes back.
    private func exitTouchBar() {
        guard TouchBarMotion.style == .elastica, presentedGroups.isEmpty, let root = basicView?.view else {
            dismissTouchBar()
            return
        }
        TouchBarMotion.pullIn(root) { [weak self] in self?.dismissTouchBar() }
    }

    @objc private func dismissTouchBar() {
        // When every item is filtered out by matchAppId, items is empty but
        // the previously presented Toque bar must still be dismissed.
        switch BarOutput.current {
        case .touchBar: minimizeSystemModal(touchBar)
        case .screen: ScreenBarController.shared.hide()
        case .none: break
        }
        isTouchBarPresented = false
        if !presentedGroups.isEmpty {
            releasePresentedGroup()
            touchBar.delegate = self
            touchBar.defaultItemIdentifiers = [basicViewIdentifier]
            if BarOutput.current == .screen { ScreenBarController.shared.setRoot(basicView?.view) }
        }
        updateControlStripPresence()
        layoutChanges.send()
    }

    /// Shows the main bar again after a group replaced it. The main bar's items still exist (a group only swaps
    /// the delegate and the identifiers of the shared bar), so they are shown again instead of reloading the
    /// preset, which would rebuild every widget.
    func closeGroup() {
        releasePresentedGroup()
        touchBar.delegate = self
        touchBar.defaultItemIdentifiers = []
        touchBar.defaultItemIdentifiers = [basicViewIdentifier]
        if BarOutput.current == .screen { ScreenBarController.shared.setRoot(basicView?.view) }
        if let view = basicView?.view {
            TouchBarMotion.enter(view, from: .left)
            TouchBarMotion.announce("volta", root: view)
        }
        layoutChanges.send()
    }

    @objc func resetControlStrip() {
        dismissTouchBar()
        updateActiveApp()
    }

    // MARK: The bar on screen

    /// On screen and showing (not dismissed by the exit button or an app in the blocklist).
    var isScreenBarShown: Bool { BarOutput.current == .screen && isTouchBarPresented }

    /// Moves the bar to the screen or back to the Touch Bar. The items are made again for the new output, so
    /// nothing of the old one keeps a view.
    func setScreenBar(_ on: Bool) {
        guard on != ScreenBarSettings.isOn else {
            // Already there; on: bring it back if it was dismissed.
            if on, !isTouchBarPresented { updateActiveApp() }
            return
        }
        if isTouchBarPresented { dismissTouchBar() }
        ScreenBarSettings.isOn = on
        if !on { ScreenBarController.shared.tearDown() }
        reloadPreset(path: lastPresetPath)
        updateControlStripPresence()
    }

    func toggleScreenBar() {
        setScreenBar(!isScreenBarShown)
    }

    func touchBar(_: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        if identifier == basicViewIdentifier {
            return basicView
        }

        return nil
    }

    func createItem(forIdentifier identifier: NSTouchBarItem.Identifier, definition item: BarItemDefinition) -> NSTouchBarItem? {
        var barItem: NSTouchBarItem!
        switch item.type {
        case .theme:
            return nil
        case .volumeCord:
            barItem = VolumeCordBarItem(identifier: identifier)
        case .space:
            barItem = SpaceBarItem(identifier: identifier)
        case let .palco(title, highlight, dim):
            barItem = PalcoBarItem(identifier: identifier, name: PalcoName(title: title, highlight: highlight, dim: dim))
        case let .channel(id: id, placeholder: placeholder):
            barItem = ChannelBarItem(identifier: identifier, channel: id, placeholder: placeholder)
        case .claudeCode:
            barItem = ClaudeCodeBarItem(identifier: identifier)
        case let .suggestions(count: count):
            barItem = SuggestionsBarItem(identifier: identifier, count: count)
        case let .browserTabs(count: count):
            barItem = TabsBarItem(identifier: identifier, count: count)
        case let .askClaude(title: title, prompt: prompt, model: model, input: input, output: output):
            barItem = AskClaudeBarItem(identifier: identifier, title: title, prompt: prompt, model: model, input: input, output: output)
        case let .httpJson(url: url, path: path, format: format, decimals: decimals, refreshInterval: interval):
            barItem = HTTPJSONBarItem(identifier: identifier, url: url, path: path, format: format, decimals: decimals, interval: interval)
        case let .staticButton(title: title):
            barItem = CustomButtonTouchBarItem(identifier: identifier, title: title)
        case let .appleScriptTitledButton(source: source, refreshInterval: interval, alternativeImages: alternativeImages):
            barItem = AppleScriptTouchBarItem(identifier: identifier, source: source, interval: interval, alternativeImages: alternativeImages)
        case let .shellScriptTitledButton(source: source, refreshInterval: interval):
            barItem = ShellScriptTouchBarItem(identifier: identifier, source: source, interval: interval)
        case let .timeButton(formatTemplate: template, timeZone: timeZone, locale: locale):
            barItem = TimeTouchBarItem(identifier: identifier, formatTemplate: template, timeZone: timeZone, locale: locale)
        case .battery:
            barItem = BatteryBarItem(identifier: identifier)
        case let .cpu(refreshInterval: refreshInterval):
            barItem = CPUBarItem(identifier: identifier, refreshInterval: refreshInterval)
        case let .codexToday(refreshInterval: refreshInterval):
            barItem = CodexTodayBarItem(identifier: identifier, refreshInterval: refreshInterval)
        case let .codexQuota(refreshInterval: refreshInterval):
            barItem = CodexQuotaBarItem(identifier: identifier, refreshInterval: refreshInterval)
        case let .dock(autoResize: autoResize, filter: regexString):
            if let regexString = regexString {
                guard let regex = try? NSRegularExpression(pattern: regexString, options: []) else {
                    barItem = CustomButtonTouchBarItem(identifier: identifier, title: "Bad regex")
                    break
                }
                barItem = AppScrubberTouchBarItem(identifier: identifier, autoResize: autoResize, filter: regex)
            } else {
                barItem = AppScrubberTouchBarItem(identifier: identifier, autoResize: autoResize)
            }
        case .volume:
            if case let .image(source)? = item.additionalParameters[.image] {
                barItem = VolumeViewController(identifier: identifier, image: source.image)
            } else {
                barItem = VolumeViewController(identifier: identifier)
            }
        case let .brightness(refreshInterval: interval):
            if case let .image(source)? = item.additionalParameters[.image] {
                barItem = BrightnessViewController(identifier: identifier, refreshInterval: interval, image: source.image)
            } else {
                barItem = BrightnessViewController(identifier: identifier, refreshInterval: interval)
            }
        case let .keyboardBrightness(refreshInterval: interval):
            if case let .image(source)? = item.additionalParameters[.image] {
                barItem = KeyboardBrightnessViewController(identifier: identifier, refreshInterval: interval, image: source.image)
            } else {
                barItem = KeyboardBrightnessViewController(identifier: identifier, refreshInterval: interval)
            }
        case let .weather(interval: interval, units: units, api_key: api_key, icon_type: icon_type):
            barItem = WeatherBarItem(identifier: identifier, interval: interval, units: units, api_key: api_key, icon_type: icon_type)
        case let .yandexWeather(interval: interval):
            barItem = YandexWeatherBarItem(identifier: identifier, interval: interval)
        case let .currency(interval: interval, from: from, to: to, full: full):
            barItem = CurrencyBarItem(identifier: identifier, interval: interval, from: from, to: to, full: full)
        case .inputsource:
            barItem = InputSourceBarItem(identifier: identifier)
        case let .music(interval: interval, disableMarquee: disableMarquee):
            barItem = MusicBarItem(identifier: identifier, interval: interval, disableMarquee: disableMarquee)
        case let .group(items: items, showsIcon: showsIcon):
            barItem = GroupBarItem(identifier: identifier, items: items, showsIcon: showsIcon) { [weak self] identifier, definition in
                self?.createItem(forIdentifier: identifier, definition: definition)
            }
        case .nightShift:
            barItem = NightShiftBarItem(identifier: identifier)
        case .dnd:
            barItem = DnDBarItem(identifier: identifier)
        case let .pomodoro(workTime: workTime, restTime: restTime):
            barItem = PomodoroBarItem(identifier: identifier, workTime: workTime, restTime: restTime)
        case let .network(flip: flip, units: units):
            barItem = NetworkBarItem(identifier: identifier, flip: flip, units: units)
        case .darkMode:
            barItem = DarkModeBarItem(identifier: identifier)
        case let .sidecar(deviceName: deviceName):
            barItem = SidecarBarItem(identifier: identifier, deviceName: deviceName)
        case let .eject(volumes: volumes):
            barItem = EjectBarItem(identifier: identifier, volumes: volumes)
        case let .bluetoothBattery(device: device):
            barItem = BluetoothBatteryBarItem(identifier: identifier, address: device, parts: [.main])
        case let .airpodsBattery(device: device):
            barItem = BluetoothBatteryBarItem(identifier: identifier, address: device, parts: [.left, .right, .case_])
        case let .swipe(direction: direction, fingers: fingers, minOffset: minOffset, sourceApple: sourceApple, sourceBash: sourceBash):
            barItem = SwipeItem(identifier: identifier, direction: direction, fingers: fingers, minOffset: minOffset, sourceApple: sourceApple, sourceBash: sourceBash)
        case let .upnext(from: from, to: to, maxToShow: maxToShow, autoResize: autoResize):
            barItem = UpNextScrubberTouchBarItem(identifier: identifier, interval: 60, from: from, to: to, maxToShow: maxToShow, autoResize: autoResize)
        }

        if let action = self.action(forItem: item), let item = barItem as? CustomButtonTouchBarItem {
            item.actions.append(ItemAction(trigger: .singleTap, action))
        }
        if let longAction = self.longAction(forItem: item), let item = barItem as? CustomButtonTouchBarItem {
            item.actions.append(ItemAction(trigger: .longTap, longAction))
        }
        
        if let touchBarItem = barItem as? CustomButtonTouchBarItem {
            for action in item.actions {
                touchBarItem.actions.append(ItemAction(trigger: action.trigger, self.closure(for: action)))
            }
        }
        if case let .bordered(bordered)? = item.additionalParameters[.bordered], let item = barItem as? CustomButtonTouchBarItem {
            item.isBordered = bordered
        }
        if case let .background(color)? = item.additionalParameters[.background], let item = barItem as? CustomButtonTouchBarItem {
            item.backgroundColor = color
        }
        if case let .text(role)? = item.additionalParameters[.role], let button = barItem as? CustomButtonTouchBarItem {
            button.role = role
        }
        if case let .width(value)? = item.additionalParameters[.width] {
            if let group = barItem as? GroupBarItem {
                group.width = value
            } else if let widthBarItem = barItem as? CanSetWidth {
                widthBarItem.setWidth(value: value)
            }
        }
        if case let .image(source)? = item.additionalParameters[.image], let item = barItem as? CustomButtonTouchBarItem {
            item.image = source.image
        }
        if case let .image(source)? = item.additionalParameters[.image], let group = barItem as? GroupBarItem {
            group.iconImage = source.image
        }
        if case let .title(value)? = item.additionalParameters[.title] {
            if let item = barItem as? GroupBarItem {
                item.collapsedRepresentationLabel = value
            } else if let item = barItem as? CustomButtonTouchBarItem {
                item.title = value
            }
        }
        if let label = item.text(.label), !label.isEmpty {
            (barItem as? CustomButtonTouchBarItem)?.spokenLabel = label
            (barItem as? GroupBarItem)?.spokenLabel = label
        }
        ItemStyle(definition: item, theme: theme).apply(to: barItem)
        return barItem
    }
    
    func closure(for action: Action) -> (() -> Void)? {
        switch action.value {
        case let .hidKey(keycode: keycode):
            return { HIDPostAuxKey(keycode) }
        case let .keyPress(keycode: keycode):
            return { GenericKeyPress(keyCode: CGKeyCode(keycode)).send() }
        case let .keyCombo(keycode: keycode, modifiers: modifiers):
            return { GenericKeyCombo(keyCode: CGKeyCode(keycode), modifiers: modifiers).send() }
        case let .keyCharacter(key: key, modifiers: modifiers):
            return { KeyLayout.press(key, modifiers) }
        case let .appleScript(source: source):
            guard let appleScript = source.appleScript else {
                print("cannot create apple script for item \(action)")
                return {}
            }
            return {
                DispatchQueue.appleScriptQueue.async {
                    var error: NSDictionary?
                    appleScript.executeAndReturnError(&error)
                    if let error = error {
                        print("error \(error) when handling \(action) ")
                    }
                }
            }
        case let .shellScript(executable: executable, parameters: parameters):
            return {
                let task = Process()
                task.launchPath = executable
                task.arguments = parameters
                task.launch()
            }
        case let .openUrl(url: url):
            return {
                if let url = URL(string: url), NSWorkspace.shared.open(url) {
                    #if DEBUG
                        print("URL was successfully opened")
                    #endif
                } else {
                    print("error", url)
                }
            }
        case let .custom(closure: closure):
            return closure
        case .none:
            return nil
        }
    }

    func action(forItem item: BarItemDefinition) -> (() -> Void)? {
        switch item.legacyAction {
        case let .hidKey(keycode: keycode):
            return { HIDPostAuxKey(keycode) }
        case let .keyPress(keycode: keycode):
            return { GenericKeyPress(keyCode: CGKeyCode(keycode)).send() }
        case let .keyCombo(keycode: keycode, modifiers: modifiers):
            return { GenericKeyCombo(keyCode: CGKeyCode(keycode), modifiers: modifiers).send() }
        case let .keyCharacter(key: key, modifiers: modifiers):
            return { KeyLayout.press(key, modifiers) }
        case let .appleScript(source: source):
            guard let appleScript = source.appleScript else {
                print("cannot create apple script for item \(item)")
                return {}
            }
            return {
                DispatchQueue.appleScriptQueue.async {
                    var error: NSDictionary?
                    appleScript.executeAndReturnError(&error)
                    if let error = error {
                        print("error \(error) when handling \(item) ")
                    }
                }
            }
        case let .shellScript(executable: executable, parameters: parameters):
            return {
                let task = Process()
                task.launchPath = executable
                task.arguments = parameters
                task.launch()
            }
        case let .openUrl(url: url):
            return {
                if let url = URL(string: url), NSWorkspace.shared.open(url) {
                    #if DEBUG
                        print("URL was successfully opened")
                    #endif
                } else {
                    print("error", url)
                }
            }
        case let .custom(closure: closure):
            return closure
        case .none:
            return nil
        }
    }

    func longAction(forItem item: BarItemDefinition) -> (() -> Void)? {
        switch item.legacyLongAction {
        case let .hidKey(keycode: keycode):
            return { HIDPostAuxKey(keycode) }
        case let .keyPress(keycode: keycode):
            return { GenericKeyPress(keyCode: CGKeyCode(keycode)).send() }
        case let .appleScript(source: source):
            guard let appleScript = source.appleScript else {
                print("cannot create apple script for item \(item)")
                return {}
            }
            return {
                var error: NSDictionary?
                appleScript.executeAndReturnError(&error)
                if let error = error {
                    print("error \(error) when handling \(item) ")
                }
            }
        case let .shellScript(executable: executable, parameters: parameters):
            return {
                let task = Process()
                task.launchPath = executable
                task.arguments = parameters
                task.launch()
            }
        case let .openUrl(url: url):
            return {
                if let url = URL(string: url), NSWorkspace.shared.open(url) {
                    #if DEBUG
                        print("URL was successfully opened")
                    #endif
                } else {
                    print("error", url)
                }
            }
        case let .custom(closure: closure):
            return closure
        case .none:
            return nil
        }
    }
}

protocol CanSetWidth {
    func setWidth(value: CGFloat)
}

extension TouchBarController: RunningTouchBar {
    var panelWidth: CGFloat? {
        guard TouchBarHardware.isPresent else { return nil }
        let size = MTMRMainTouchBarSize()
        return size.height == TouchBarMetrics.height && size.width > 0 ? size.width : nil
    }

    var presentedBar: NSTouchBar? { isTouchBarPresented ? touchBar : nil }

    var layoutAnchor: NSView? {
        guard isTouchBarPresented else { return nil }
        if let group = presentedGroups.last { return group.layoutAnchor }
        return basicView?.view
    }
}

extension NSCustomTouchBarItem: CanSetWidth {
    func setWidth(value: CGFloat) {
        view.widthAnchor.constraint(equalToConstant: value).isActive = true
    }
}

extension NSPopoverTouchBarItem: CanSetWidth {
    func setWidth(value: CGFloat) {
        view?.widthAnchor.constraint(equalToConstant: value).isActive = true
    }
}

extension BarItemDefinition {
    var align: Align {
        if case let .align(result)? = additionalParameters[.align] {
            return result
        }
        return .center
    }
}

// MARK: - Styles

/// The preset's `"type": "theme"` item. `background` colours the whole bar (also open groups); the other keys are
/// defaults for every item that does not set its own: `buttonBackground`, `textColor`, `iconColor`, `borderColor`,
/// `borderWidth`, `cornerRadius`, `trackColor`, `trackBackground`.
struct Theme {
    /// The theme of the preset being shown, set when it loads (before its items are made).
    static var current = Theme()

    var barBackground: NSColor?
    var buttonBackground: NSColor?
    var textColor: NSColor?
    var iconColor: NSColor?
    var borderColor: NSColor?
    var borderWidth: CGFloat?
    var cornerRadius: CGFloat?
    var trackColor: NSColor?
    var trackBackground: NSColor?
    /// "elastica": rings that squash like jelly, a ripple through the neighbours, groups that drop in.
    /// "palco": elastica on paper, a marker highlight, stamps and the mascot.
    var motion: String?
    /// Highlight under the finger and default slider value; stamps; the palco mascot.
    var accentColor: NSColor?
    var stampColor: NSColor?
    var characterColor: NSColor?
    /// Paper behind the buttons: "grid", "dots", "lines" or "none".
    var pattern: String?
    var patternColor: NSColor?
    var patternOpacity: CGFloat?
    var patternSpacing: CGFloat?
    /// A font family or font file, and its weight, for titles drawn by the theme (palco).
    var font: String?
    var fontWeight: CGFloat?
    /// The look of every button body: a material shortcut (ThemeMaterial) and the keys it stands for.
    var material: String?
    var buttonGradient: [NSColor]?
    var borderGradient: [NSColor]?
    var highlight: CGFloat?
    var shadow: CGFloat?
    var buttonOpacity: CGFloat?
    /// The bar as a gradient (replaces `background`), at `backgroundAngle` degrees (90 = top to bottom).
    var backgroundGradient: [NSColor]?
    var backgroundAngle: CGFloat?
    /// An RGB effect on the bar, the buttons, their outlines or their text (BarEffects).
    var effect: BarEffect?
    /// The theme file it came from, to watch it for changes.
    var sourceFile: URL?

    init() {}

    /// The preset's theme item, filled in from its theme file (`"use"`). A theme picked in the status menu
    /// replaces the preset's theme altogether.
    /// `override`: the theme picked in the status menu (tests pass nil).
    init(definition: BarItemDefinition?, override: String? = ThemeLibrary.override) {
        read(definition, override: override)
        applyMaterialDefaults()
    }

    private mutating func read(_ definition: BarItemDefinition?, override: String?) {
        if let picked = override, let dict = ThemeLibrary.load(picked) {
            fill(from: dict)
            sourceFile = ThemeLibrary.fileURL(for: picked)
            return
        }
        guard let definition = definition else { return }
        barBackground = definition.background
        buttonBackground = definition.color(.buttonBackground)
        textColor = definition.color(.textColor)
        iconColor = definition.color(.iconColor)
        borderColor = definition.color(.borderColor)
        borderWidth = definition.number(.borderWidth)
        cornerRadius = definition.number(.cornerRadius)
        trackColor = definition.color(.trackColor)
        trackBackground = definition.color(.trackBackground)
        accentColor = definition.color(.accentColor)
        stampColor = definition.color(.stampColor)
        characterColor = definition.color(.characterColor)
        patternColor = definition.color(.patternColor)
        patternOpacity = definition.number(.patternOpacity)
        patternSpacing = definition.number(.patternSpacing)
        fontWeight = definition.number(.fontWeight)
        motion = definition.text(.motion)
        pattern = definition.text(.pattern)
        font = definition.text(.font)
        material = definition.text(.material)
        buttonGradient = definition.colors(.buttonGradient)
        borderGradient = definition.colors(.borderGradient)
        backgroundGradient = definition.colors(.backgroundGradient)
        backgroundAngle = definition.number(.backgroundAngle)
        highlight = definition.number(.highlight)
        shadow = definition.number(.shadow)
        buttonOpacity = definition.number(.buttonOpacity)
        effect = definition.effect
        if let use = definition.text(.use), let dict = ThemeLibrary.load(use) {
            fill(from: dict)
            sourceFile = ThemeLibrary.fileURL(for: use)
        }
    }

    /// Paints the bar (main bar or open group) and marks it as a bar root. A gradient or a bar-wide effect
    /// goes into a backdrop view at the bottom of the bar, with the pattern between them.
    func applyBarBackground(to view: NSView) {
        view.identifier = BarRoot.identifier
        view.subviews.filter { $0 is BarBackdropView }.forEach { $0.removeFromSuperview() }
        let gradient = backgroundGradient.flatMap { $0.isEmpty ? nil : $0 }
        let barEffect = effect.flatMap { $0.isActive && $0.target == .background ? $0 : nil }
        guard let color = housingColor ?? (barEffect != nil ? NSColor.black : nil) else { return }
        view.wantsLayer = true
        view.layer?.backgroundColor = color.cgColor
        view.layer?.sublayers?.filter { $0.name == "mtmr.grade" }.forEach { $0.removeFromSuperlayer() }
        guard gradient != nil || barEffect != nil else {
            if let layer = view.layer { addPattern(to: layer) }
            return
        }
        let theme = self
        let backdrop = BarBackdropView(gradient: gradient, angle: backgroundAngle ?? 90, effect: barEffect,
                                       pattern: { layer in theme.addPattern(to: layer) })
        backdrop.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backdrop, positioned: .below, relativeTo: nil)
        NSLayoutConstraint.activate([
            backdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backdrop.topAnchor.constraint(equalTo: view.topAnchor),
            backdrop.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    /// The paper: hairlines every `patternSpacing` pt (grid, lines) or dots, in the pattern colour at
    /// `patternOpacity`, under everything (zPosition -1), wide enough for the whole bar. Palco defaults to
    /// the landing's squared paper (10 pt, ink at 7.5%, 5% on dark paper).
    func addPattern(to layer: CALayer) {
        layer.sublayers?.filter { $0.name == "mtmr.grade" }.forEach { $0.removeFromSuperlayer() }
        let kind = pattern ?? (motion == "palco" ? "grid" : "none")
        guard kind != "none" else { return }
        let ink = patternColor ?? textColor ?? Palco.mata
        let spacing = max(4, patternSpacing ?? 10)
        let grid = CAShapeLayer()
        grid.name = "mtmr.grade"
        grid.zPosition = -1
        let width: CGFloat = 2400
        let height = TouchBarMetrics.height
        let flipped = layer.contentsAreFlipped()
        let path = CGMutablePath()
        // Rows 4 pt below the top and every `spacing` after, as on the landing (background-position -1px 4px).
        var rows: [CGFloat] = []
        var y: CGFloat = 4
        while y < height { rows.append(flipped ? y : height - y - 1); y += spacing }
        switch kind {
        case "dots":
            var x: CGFloat = spacing / 2
            while x < width {
                for row in rows { path.addEllipse(in: CGRect(x: x - 0.75, y: row - 0.25, width: 1.5, height: 1.5)) }
                x += spacing
            }
        case "lines":
            for row in rows { path.addRect(CGRect(x: 0, y: row, width: width, height: 1)) }
        default:
            var x: CGFloat = -1
            while x < width { path.addRect(CGRect(x: x, y: 0, width: 1, height: height)); x += spacing }
            for row in rows { path.addRect(CGRect(x: 0, y: row, width: width, height: 1)) }
        }
        grid.path = path
        let dark = (ink.usingColorSpace(.sRGB)?.brightnessComponent ?? 0) > 0.6
        grid.fillColor = ink.withAlphaComponent(patternOpacity ?? (dark ? 0.05 : 0.075)).cgColor
        grid.frame = CGRect(x: 0, y: 0, width: width, height: height)
        grid.contentsScale = 2
        grid.actions = ["position": NSNull(), "bounds": NSNull()]
        layer.addSublayer(grid)
    }
}

/// An item's own style keys, falling back to the theme.
struct ItemStyle {
    let ownBackground: NSColor?
    let themeBackground: NSColor?
    let explicitlyBorderless: Bool
    let textColor: NSColor?
    let iconColor: NSColor?
    let borderColor: NSColor?
    let borderWidth: CGFloat?
    let cornerRadius: CGFloat?
    let trackColor: NSColor?
    let trackBackground: NSColor?
    let accentColor: NSColor?
    let knobBackground: NSColor?
    let width: CGFloat?
    let knobImage: NSImage?
    /// The look keys written on the item and in the theme, merged in `material(drawsBody:)`.
    let itemMaterial: MaterialKeys
    let themeMaterial: MaterialKeys
    let darkBar: Bool
    /// The effect this item draws on itself (its own, or the theme's when that one is on the buttons).
    let effect: BarEffect?

    init(definition item: BarItemDefinition, theme: Theme) {
        ownBackground = item.background
        themeBackground = theme.buttonBackground
        if case let .bordered(bordered)? = item.additionalParameters[.bordered] {
            explicitlyBorderless = !bordered
        } else {
            explicitlyBorderless = false
        }
        textColor = item.color(.textColor) ?? theme.textColor
        iconColor = item.color(.iconColor) ?? theme.iconColor
        borderColor = item.color(.borderColor) ?? theme.borderColor
        borderWidth = item.number(.borderWidth) ?? theme.borderWidth
        cornerRadius = item.number(.cornerRadius) ?? theme.cornerRadius
        trackColor = item.color(.trackColor) ?? theme.trackColor
        trackBackground = item.color(.trackBackground) ?? theme.trackBackground
        accentColor = item.color(.accentColor) ?? theme.accentColor
        // Behind the knob icon: a pill in the button colour, so the icon reads like the other buttons.
        knobBackground = item.color(.buttonBackground) ?? theme.buttonBackground ?? theme.barBackground
        if case let .width(value)? = item.additionalParameters[.width] { width = value } else { width = nil }
        if case let .image(source)? = item.additionalParameters[.image] { knobImage = source.image } else { knobImage = nil }
        itemMaterial = MaterialKeys(material: ThemeMaterial(name: item.text(.material)), gradient: item.colors(.buttonGradient),
                                    background: item.background ?? item.color(.buttonBackground),
                                    borderGradient: item.colors(.borderGradient), borderColor: item.color(.borderColor),
                                    borderWidth: item.number(.borderWidth), cornerRadius: item.number(.cornerRadius),
                                    highlight: item.number(.highlight), shadow: item.number(.shadow), opacity: item.number(.buttonOpacity))
        themeMaterial = theme.materialKeys
        darkBar = theme.isDark
        effect = BarEffect.forButton(item: item.effect, theme: theme.effect)
    }

    /// The body this item gets, or nil for the old drawing. `drawsBody`: the widget has a body at all
    /// (borderless widgets stay borderless unless the item names a material).
    func material(drawsBody: Bool) -> ButtonMaterial? {
        guard !explicitlyBorderless, drawsBody || itemMaterial.material != nil else { return nil }
        return ButtonMaterial.resolve(item: itemMaterial, theme: themeMaterial, dark: darkBar, palco: TouchBarMotion.palco)
    }

    /// Whether a group must be drawn as an Toque button to show this style. `"bordered": false` too: the
    /// system's titled button always has its light background (MTMR #189).
    var stylesGroup: Bool {
        explicitlyBorderless || ownBackground != nil || (themeBackground != nil && !explicitlyBorderless) || textColor != nil ||
            iconColor != nil || borderColor != nil || borderWidth != nil || cornerRadius != nil ||
            material(drawsBody: true) != nil || effect != nil
    }

    func apply(to barItem: NSTouchBarItem) {
        if let button = barItem as? CustomButtonTouchBarItem {
            apply(to: button)
        } else if let middle = barItem as? FillsMiddle {
            middle.style = { button in self.apply(to: button) }
        } else if let group = barItem as? GroupBarItem, stylesGroup || TouchBarMotion.palco {
            let level = group.levelKind
            group.applyStyle(width: width) { button in
                if self.explicitlyBorderless { button.isBordered = false }
                if let color = self.ownBackground { button.backgroundColor = color }
                self.apply(to: button)
                // Palco: the brightness and volume groups show their level under the icon.
                if TouchBarMotion.palco, let level = level {
                    button.level = level == "volume"
                        ? { PalcoMac.shared.mudo ? 0 : PalcoMac.shared.volume }
                        : { PalcoMac.shared.brilho }
                }
            }
        } else if let slider = (barItem as? SliderBarItem)?.sliderItem {
            // Without a knob image the slider keeps the system cell, which has no colours to set.
            let elasticText = TouchBarMotion.style == .elastica && textColor != nil
            // The knob follows the material (glass knob on a glass bar); Elástica and Palco draw their own.
            let knob = TouchBarMotion.style == .elastica ? nil : material(drawsBody: true)
            if !(slider.cell is CustomSliderCell), trackColor != nil || trackBackground != nil || iconColor != nil || elasticText || TouchBarMotion.palco || knob != nil {
                slider.useCustomCell()
            }
            guard let cell = slider.cell as? CustomSliderCell else { return }
            cell.material = knob
            cell.showsSound = barItem is VolumeViewController
            cell.trackColor = trackColor
            cell.trackBackground = trackBackground
            cell.knobBackground = knobBackground
            cell.textColor = textColor
            cell.accentColor = accentColor
            if let color = iconColor {
                cell.knobColor = color
                if let knob = knobImage { cell.knobImage = knob }
            }
            slider.needsDisplay = true
        }
    }

    func apply(to button: CustomButtonTouchBarItem) {
        if TouchBarMotion.palco {
            // Palco: no bezels and no rings, ink on paper; a button with its own background becomes a stamp.
            if let color = button.backgroundColor ?? ownBackground {
                button.stampColor = color
                button.backgroundColor = nil
            }
            if button.isBordered { button.isBordered = false }
            button.textColor = textColor ?? Palco.tinta
            button.iconColor = iconColor ?? Palco.tinta
            return
        }
        if let color = textColor { button.textColor = color }
        if let color = iconColor { button.iconColor = color }
        let drawsBody = (button.isBordered && !explicitlyBorderless) || button.backgroundColor != nil || ownBackground != nil
        if let material = material(drawsBody: drawsBody) {
            // A material draws the whole body; the old ring and bezel keys are part of it.
            button.material = material
        } else {
            button.material = nil
            // The theme's button colour only goes to buttons that draw a background: borderless widgets
            // (Do Not Disturb, Night Shift...) and "bordered": false stay borderless.
            if ownBackground == nil, let color = themeBackground, button.isBordered, !explicitlyBorderless {
                button.backgroundColor = color
            }
            if button.isBordered || button.backgroundColor != nil {
                if let color = borderColor { button.borderColor = color }
                if let value = borderWidth { button.borderWidth = value }
                if let value = cornerRadius { button.cornerRadius = value }
            }
        }
        // Effects on the fill and the outline need a body; text effects go on any button.
        if let effect = effect, effect.target == .text || button.material != nil || button.isBordered || button.backgroundColor != nil {
            button.effect = effect
        } else {
            button.effect = nil
        }
    }
}

/// Volume, brightness and keyboard brightness: items that are a CustomSlider.
protocol SliderBarItem: AnyObject {
    var sliderItem: CustomSlider! { get }
}

extension VolumeViewController: SliderBarItem {}
extension BrightnessViewController: SliderBarItem {}
extension KeyboardBrightnessViewController: SliderBarItem {}

extension BarItemDefinition {
    var background: NSColor? {
        if case let .background(color)? = additionalParameters[.background] { return color }
        return nil
    }

    func color(_ key: GeneralParameters.CodingKeys) -> NSColor? {
        if case let .color(color)? = additionalParameters[key] { return color }
        return nil
    }

    func number(_ key: GeneralParameters.CodingKeys) -> CGFloat? {
        if case let .number(value)? = additionalParameters[key] { return value }
        return nil
    }

    func text(_ key: GeneralParameters.CodingKeys) -> String? {
        if case let .text(value)? = additionalParameters[key] { return value }
        return nil
    }

    func colors(_ key: GeneralParameters.CodingKeys) -> [NSColor]? {
        if case let .colors(value)? = additionalParameters[key] { return value }
        return nil
    }

    var effect: BarEffect? {
        if case let .effect(value)? = additionalParameters[.effect] { return value }
        return nil
    }
}

// MARK: - Motion

/// Small animations for the bar: a button follows the finger, a group slides in. Short and springy, and
/// fades only when the system asks for reduced motion.
enum TouchBarMotion {
    enum Side { case left, right }
    enum Style { case standard, elastica }

    /// From the theme's "motion" key.
    static var style: Style = .standard
    /// "motion": "palco": the elástica motion on squared paper, a yellow highlight under the
    /// finger instead of the filled ring, mango stamps, and the mascot in the middle (PalcoView).
    static var palco = false
    /// Bar changes for the palco: userInfo "modo" = entrar, volta, ida or sair ("x": the symbol, for sair).
    static let palcoNotification = Notification.Name("io.github.jotage0410.toque.palcoTroca")

    static func announce(_ modo: String, root: NSView?, x: CGFloat? = nil) {
        guard palco, let root = root else { return }
        var info: [String: Any] = ["modo": modo]
        if let x = x { info["x"] = x }
        NotificationCenter.default.post(name: palcoNotification, object: root, userInfo: info)
    }
    /// Icon and title colour while a ring is filled by the finger (the bar colour, so it reads cut out).
    static var pressedTint: NSColor = .black
    /// The button under the finger last, for the exit animation (the symbol that pulls the bar in).
    private static weak var lastPressed: NSView?

    static var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// Pressed: shrinks and dims quickly. Released: springs back, from wherever the press animation got to.
    static func press(_ view: NSView, down: Bool) {
        if down { lastPressed = view }
        if style == .elastica {
            tell(view, down: down)
            jelly(view, down: down)
            if down { ripple(from: view) }
            return
        }
        view.wantsLayer = true
        guard let layer = view.layer else { return }
        let target = down && !reduceMotion ? scaled(0.92, in: view.bounds) : CATransform3DIdentity
        let targetOpacity: Float = down ? 0.72 : 1
        let currentTransform = layer.presentation()?.transform ?? layer.transform
        let currentOpacity = layer.presentation()?.opacity ?? layer.opacity

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = target
        layer.opacity = targetOpacity
        CATransaction.commit()

        let move: CABasicAnimation
        if down {
            move = CABasicAnimation(keyPath: "transform")
            move.duration = 0.08
            move.timingFunction = CAMediaTimingFunction(name: .easeOut)
        } else {
            let spring = CASpringAnimation(keyPath: "transform")
            spring.stiffness = 520
            spring.damping = 20
            spring.duration = spring.settlingDuration
            move = spring
        }
        move.fromValue = currentTransform
        move.toValue = target
        layer.add(move, forKey: "mtmr.press")

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = currentOpacity
        fade.toValue = targetOpacity
        fade.duration = down ? 0.08 : 0.22
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(fade, forKey: "mtmr.pressFade")
    }

    /// The items of a bar (main bar or group) arrive from one side, one after another. The items move, not the
    /// bar, so the theme's background stays put.
    static func enter(_ container: NSView, from side: Side) {
        if style == .elastica {
            drop(container)
            return
        }
        let views = (container as? NSStackView)?.arrangedSubviews ?? container.subviews
        let ordered = side == .right ? views : views.reversed()
        let distance: CGFloat = side == .right ? 36 : -36
        let now = CACurrentMediaTime()
        for (index, view) in ordered.enumerated() {
            view.wantsLayer = true
            guard let layer = view.layer else { continue }
            let begin = now + Double(min(index, 8)) * 0.018

            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0
            fade.toValue = 1
            fade.duration = 0.2
            fade.beginTime = begin
            fade.fillMode = .backwards
            fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
            layer.add(fade, forKey: "mtmr.enterFade")

            guard !reduceMotion else { continue }
            let slide = CASpringAnimation(keyPath: "transform")
            slide.stiffness = 340
            slide.damping = 26
            slide.fromValue = CATransform3DMakeTranslation(distance, 0, 0)
            slide.toValue = CATransform3DIdentity
            slide.duration = slide.settlingDuration
            slide.beginTime = begin
            slide.fillMode = .backwards
            layer.add(slide, forKey: "mtmr.enterSlide")
        }
    }

    // MARK: Elástica

    static let elasticaNotification = Notification.Name("io.github.jotage0410.toque.elasticaPress")

    /// Pressed: the ring fills and squashes wider and flatter from its base. Released: it springs back with a wobble.
    private static func jelly(_ view: NSView, down: Bool) {
        view.wantsLayer = true
        guard let layer = view.layer else { return }
        ((view as? NSButton)?.cell as? CustomButtonCell)?.parentItem?.setPressedFill(down)
        let target = down && !reduceMotion ? squashed(1.1, 0.8, lift: 0, in: view.bounds, layer: layer) : CATransform3DIdentity
        let current = layer.presentation()?.transform ?? layer.transform
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = target
        layer.opacity = 1
        CATransaction.commit()

        let move: CABasicAnimation
        if down {
            move = CABasicAnimation(keyPath: "transform")
            move.duration = 0.07
            move.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0.7, 0.4, 1)
        } else {
            let spring = CASpringAnimation(keyPath: "transform")
            spring.stiffness = 320
            spring.damping = 11
            spring.duration = spring.settlingDuration
            move = spring
        }
        move.fromValue = current
        move.toValue = target
        layer.add(move, forKey: "mtmr.press")
    }

    /// Tells the cord and the palco that a button of their bar was pressed or let go: where ("x", in the bar),
    /// "down", and the button's "role" when it has one.
    private static func tell(_ view: NSView, down: Bool) {
        guard let root = barRoot(of: view) else { return }
        var info: [String: Any] = ["x": view.convert(NSPoint(x: view.bounds.midX, y: 0), to: root).x, "down": down]
        if let role = ((view as? NSButton)?.cell as? CustomButtonCell)?.parentItem?.role { info["role"] = role }
        NotificationCenter.default.post(name: elasticaNotification, object: root, userInfo: info)
    }

    /// A touch sends a wave through the other buttons of the bar: later and weaker the farther they are.
    private static func ripple(from pressed: NSView) {
        guard let root = barRoot(of: pressed) else { return }
        let x0 = pressed.convert(NSPoint(x: pressed.bounds.midX, y: 0), to: root).x
        guard !reduceMotion else { return }
        let now = CACurrentMediaTime()
        // The cord answers with its own vibration; a slider stays still (shaking it read as a glitch).
        for view in movingItems(in: root) where view !== pressed && !(view is CordView) && !(view is NSSlider) {
            let x = view.convert(NSPoint(x: view.bounds.midX, y: 0), to: root).x
            let distance = abs(x - x0) / 72
            guard distance <= 9 else { continue }
            let a = 1 / (1 + 0.55 * distance)
            view.wantsLayer = true
            guard let layer = view.layer else { continue }
            let b = view.bounds
            let wave = CAKeyframeAnimation(keyPath: "transform")
            wave.values = [
                CATransform3DIdentity,
                squashed(1 + 0.06 * a, 1 - 0.12 * a, lift: -2.6 * a, in: b, layer: layer),
                squashed(1 - 0.03 * a, 1 + 0.05 * a, lift: 1.4 * a, in: b, layer: layer),
                CATransform3DIdentity,
            ].map { NSValue(caTransform3D: $0) }
            wave.keyTimes = [0, 0.3, 0.62, 1]
            wave.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeOut), count: 3)
            wave.duration = 0.46
            wave.beginTime = now + Double(distance) * 0.042
            layer.add(wave, forKey: "mtmr.wave")
        }
    }

    /// A bar or group appears: its buttons fall from above and bounce on the floor, one after another.
    private static func drop(_ container: NSView) {
        let now = CACurrentMediaTime()
        let ordered = movingItems(in: container).sorted {
            $0.convert(NSPoint.zero, to: container).x < $1.convert(NSPoint.zero, to: container).x
        }
        for (index, view) in ordered.enumerated() {
            view.wantsLayer = true
            guard let layer = view.layer else { continue }
            let begin = now + Double(min(index, 16)) * 0.04
            if reduceMotion {
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 0
                fade.toValue = 1
                fade.duration = 0.2
                fade.beginTime = begin
                fade.fillMode = .backwards
                layer.add(fade, forKey: "mtmr.enterFade")
                continue
            }
            let b = view.bounds
            let fall = CAKeyframeAnimation(keyPath: "transform")
            fall.values = [
                squashed(1, 1, lift: 34, in: b, layer: layer),
                CATransform3DIdentity,
                squashed(1.14, 0.8, lift: 0, in: b, layer: layer),
                squashed(0.95, 1.06, lift: 4, in: b, layer: layer),
                squashed(1.03, 0.97, lift: 0, in: b, layer: layer),
                CATransform3DIdentity,
            ].map { NSValue(caTransform3D: $0) }
            fall.keyTimes = [0, 0.52, 0.62, 0.78, 0.9, 1]
            fall.timingFunctions = [
                CAMediaTimingFunction(controlPoints: 0.55, 0, 1, 0.55),
                CAMediaTimingFunction(controlPoints: 0.2, 0.6, 0.4, 1),
                CAMediaTimingFunction(name: .easeInEaseOut),
                CAMediaTimingFunction(name: .easeInEaseOut),
                CAMediaTimingFunction(name: .easeInEaseOut),
            ]
            fall.duration = 0.62
            fall.beginTime = begin
            fall.fillMode = .backwards
            layer.add(fall, forKey: "mtmr.enterSlide")
        }
    }

    /// Exit: everything is pulled into the symbol like a rubber band let go, then the symbol swallows itself.
    static func pullIn(_ root: NSView, completion: @escaping () -> Void) {
        let items = movingItems(in: root)
        guard !reduceMotion, let symbol = lastPressed, items.contains(where: { $0 === symbol }) else {
            completion()
            return
        }
        let xs = symbol.convert(NSPoint(x: symbol.bounds.midX, y: 0), to: root).x
        let now = CACurrentMediaTime()
        var layers: [CALayer] = []
        // Palco: the mascot first runs to the symbol and jumps in (PalcoView), so the pull starts later and the
        // symbol gulps twice: once for the mascot, once for the bar.
        announce("sair", root: root, x: xs)
        let pullDelay = palco ? 0.47 : 0
        let total = palco ? 1.0 : 0.56
        for view in items {
            view.wantsLayer = true
            guard let layer = view.layer else { continue }
            layers.append(layer)
            let b = view.bounds
            let anim = CAKeyframeAnimation(keyPath: "transform")
            if view === symbol, palco {
                let rest = CATransform3DIdentity
                anim.values = [
                    rest, rest,
                    squashed(1.28, 0.78, lift: 0, in: b, layer: layer),
                    squashed(0.9, 1.1, lift: 0, in: b, layer: layer),
                    rest, rest,
                    squashed(1.2, 0.82, lift: 0, in: b, layer: layer),
                    squashed(0.01, 0.01, lift: 0, in: b, layer: layer),
                ].map { NSValue(caTransform3D: $0) }
                anim.keyTimes = [0, 0.44, 0.49, 0.56, 0.63, 0.7, 0.82, 1]
                anim.duration = 1.0
                anim.beginTime = now
            } else if view === symbol {
                anim.values = [
                    CATransform3DIdentity,
                    squashed(1.25, 0.8, lift: 0, in: b, layer: layer),
                    squashed(0.9, 1.1, lift: 0, in: b, layer: layer),
                    squashed(0.01, 0.01, lift: 0, in: b, layer: layer),
                ].map { NSValue(caTransform3D: $0) }
                anim.keyTimes = [0, 0.4, 0.7, 1]
                anim.duration = 0.3
                anim.beginTime = now + 0.24
            } else {
                let x = view.convert(NSPoint(x: b.midX, y: 0), to: root).x
                let distance = abs(x - xs) / 72
                let toward: CGFloat = x > xs ? -1 : 1
                var stretch = CATransform3DMakeTranslation(xs - x, 0, 0)
                stretch = CATransform3DConcat(scaledAround(0.25, 1, in: b), stretch)
                anim.values = [
                    CATransform3DIdentity,
                    CATransform3DConcat(scaledAround(0.92, 1, in: b), CATransform3DMakeTranslation(-6 * toward, 0, 0)),
                    stretch,
                ].map { NSValue(caTransform3D: $0) }
                anim.keyTimes = [0, 0.28, 1]
                anim.timingFunction = CAMediaTimingFunction(controlPoints: 0.6, 0, 0.9, 0.35)
                anim.duration = 0.34
                anim.beginTime = now + pullDelay + Double(distance) * 0.016
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 1
                fade.toValue = 0
                fade.duration = 0.34
                fade.beginTime = anim.beginTime
                fade.fillMode = .forwards
                fade.isRemovedOnCompletion = false
                layer.add(fade, forKey: "mtmr.exitFade")
            }
            anim.fillMode = .both
            anim.isRemovedOnCompletion = false
            layer.add(anim, forKey: "mtmr.exit")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + total) {
            completion()
            // Once the system bar is back, the items go back to normal for the next time the bar shows.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                layers.forEach {
                    $0.removeAnimation(forKey: "mtmr.exit")
                    $0.removeAnimation(forKey: "mtmr.exitFade")
                }
            }
        }
    }

    /// The bar a view belongs to: its outermost stack view (the main bar or an open group).
    private static func barRoot(of view: NSView) -> NSView? {
        var root: NSView?
        var current = view.superview
        while let candidate = current {
            if candidate is NSStackView { root = candidate }
            current = candidate.superview
        }
        return root
    }

    /// The pieces that move on their own: buttons, sliders and the cord.
    private static func movingItems(in root: NSView) -> [NSView] {
        var result: [NSView] = []
        func visit(_ view: NSView) {
            for child in view.subviews where !child.isHidden {
                if child is NSButton || child is NSSlider || child is CordView {
                    result.append(child)
                } else {
                    visit(child)
                }
            }
        }
        visit(root)
        return result
    }

    /// Scale from the bottom edge (the floor of the bar), then lift up by `lift` points (negative: down).
    private static func squashed(_ sx: CGFloat, _ sy: CGFloat, lift: CGFloat, in bounds: NSRect, layer: CALayer) -> CATransform3D {
        let flipped = layer.superlayer?.contentsAreFlipped() ?? false
        let floorY = flipped ? bounds.maxY : bounds.minY
        let up: CGFloat = flipped ? -1 : 1
        var transform = CATransform3DMakeTranslation(bounds.midX, floorY + lift * up, 0)
        transform = CATransform3DScale(transform, sx, sy, 1)
        return CATransform3DTranslate(transform, -bounds.midX, -floorY, 0)
    }

    private static func scaledAround(_ sx: CGFloat, _ sy: CGFloat, in bounds: NSRect) -> CATransform3D {
        var transform = CATransform3DMakeTranslation(bounds.midX, bounds.midY, 0)
        transform = CATransform3DScale(transform, sx, sy, 1)
        return CATransform3DTranslate(transform, -bounds.midX, -bounds.midY, 0)
    }

    /// A layer-backed view's anchor is its corner, so scaling around the centre needs the translations.
    private static func scaled(_ factor: CGFloat, in bounds: NSRect) -> CATransform3D {
        var transform = CATransform3DMakeTranslation(bounds.midX, bounds.midY, 0)
        transform = CATransform3DScale(transform, factor, factor, 1)
        return CATransform3DTranslate(transform, -bounds.midX, -bounds.midY, 0)
    }
}
