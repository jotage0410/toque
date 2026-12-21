// Integrations: anything on the Mac can talk to the bar.
//
// - Channels: a small JSON file in <support>/channels/<id>.json, written by any program, shown by a
//   {"type": "channel", "id": "<id>"} item. The URL scheme and the `toque` command write the same files.
// - Claude Code: Claude Code hooks call `toque claude-hook`, which writes one file per session in
//   channels/claude-code/. {"type": "claudeCode"} shows the most urgent session (needs you > working >
//   done) and a tap brings its app to the front.
// - Ask Claude: {"type": "askClaude", "prompt": "..."} sends the selection (or the clipboard) to the
//   `claude` command line with the prompt and puts the answer back (replacing the selection, in the
//   clipboard or on the bar). No API key: it uses the user's own Claude Code login.
// - HTTP JSON: {"type": "httpJson", "url": "...", "path": "a.b[0]", "format": "{value}"} polls a JSON
//   endpoint and shows one value.
// - URL scheme toque://set, clear, toast, theme, reload, ask.

import AppKit

// MARK: - Channels

struct ChannelValue: Decodable {
    var title: String?
    /// An SF Symbol name ("checkmark.circle.fill"), or "icon:<name>" for a bundled icon.
    var icon: String?
    var color: String?
    var background: String?
    /// idle, busy, attention or done: busy pulses, attention blinks and taps the haptic engine once.
    var state: String?
    /// 0...1, drawn as a line under the title.
    var progress: Double?
    /// Seconds after the last change; then the item goes back to its placeholder.
    var expires: Double?
    /// A URL or an app bundle id to open on tap.
    var open: String?
}

final class Channels {
    static let shared = Channels()
    /// Posted on the main queue with the channel id as object ("deploy", "claude-code/<session>").
    static let changed = Notification.Name("io.github.jotage0410.toque.channelChanged")

    var folder: URL { customFolder ?? URL(fileURLWithPath: appSupportDirectory).appendingPathComponent("channels", isDirectory: true) }
    private let customFolder: URL?

    /// Another folder than Application Support's, for the tests.
    init(folder: URL? = nil) {
        customFolder = folder
    }
    private var stamps: [String: Date] = [:]
    private var timer: Timer?

    /// Watches channels/ (and one level of subfolders) once a second: cheap, and it also sees programs that
    /// rewrite a file in place, which a folder watcher misses.
    func start() {
        guard timer == nil else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scan()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.scan() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func scan() {
        var seen: [String: Date] = [:]
        let fm = FileManager.default
        func visit(_ dir: URL, prefix: String) {
            guard let entries = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey]) else { return }
            for url in entries {
                let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isDirectoryKey])
                if values?.isDirectory == true, prefix.isEmpty {
                    visit(url, prefix: url.lastPathComponent + "/")
                } else if url.pathExtension == "json" {
                    seen[prefix + url.deletingPathExtension().lastPathComponent] = values?.contentModificationDate ?? Date()
                }
            }
        }
        visit(folder, prefix: "")
        let changedIds = Set(seen.keys).union(stamps.keys).filter { seen[$0] != stamps[$0] }
        stamps = seen
        for id in changedIds {
            NotificationCenter.default.post(name: Self.changed, object: id)
        }
    }

    func url(_ id: String) -> URL { folder.appendingPathComponent(id + ".json") }

    /// The value and when it was written, or nil when there is none (or it expired).
    func value(_ id: String) -> (value: ChannelValue, date: Date)? {
        let file = url(id)
        guard let data = try? Data(contentsOf: file),
              let value = try? JSONDecoder().decode(ChannelValue.self, from: data) else { return nil }
        let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()
        if let expires = value.expires, Date().timeIntervalSince(date) > expires { return nil }
        return (value, date)
    }

    /// Writes a channel file (atomically) and tells the items right away.
    func set(_ id: String, _ fields: [String: Any]) {
        guard Self.isValid(id) else { return }
        let file = url(id)
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = try? JSONSerialization.data(withJSONObject: fields, options: [.prettyPrinted, .sortedKeys]) else { return }
        try? data.write(to: file, options: .atomic)
        scan()
    }

    func clear(_ id: String) {
        guard Self.isValid(id) else { return }
        try? FileManager.default.removeItem(at: url(id))
        scan()
    }

    /// Letters, digits, - _ . and one "/" level; nothing that climbs out of channels/.
    static func isValid(_ id: String) -> Bool {
        guard !id.isEmpty, !id.contains(".."), !id.hasPrefix("/"), id.split(separator: "/").count <= 2 else { return false }
        return id.allSatisfy { $0.isLetter || $0.isNumber || "-_./".contains($0) }
    }
}

extension NSImage {
    /// "checkmark.circle.fill" (SF Symbol) or "icon:bolt" (bundled icon), as a template image.
    static func channelIcon(_ name: String?) -> NSImage? {
        guard let name = name, !name.isEmpty else { return nil }
        if name.hasPrefix("icon:") { return IconLibrary.image(named: String(name.dropFirst(5))) }
        guard #available(macOS 11.0, *), let image = NSImage(systemSymbolName: name, accessibilityDescription: nil) else { return nil }
        image.isTemplate = true
        return image.withSymbolConfiguration(.init(pointSize: 15, weight: .regular)) ?? image
    }
}

/// Shared look of the integration buttons: title, icon, colours and the state effects.
class LiveButtonTouchBarItem: CustomButtonTouchBarItem {
    private var pulse: Timer?
    private var lastState: String?
    private let placeholderTitle: String

    init(identifier: NSTouchBarItem.Identifier, placeholder: String) {
        placeholderTitle = placeholder
        super.init(identifier: identifier, title: placeholder)
    }

    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(title: String?, icon: NSImage?, color: NSColor?, background: NSColor?, state: String?) {
        self.title = title ?? placeholderTitle
        image = icon
        if let color = color {
            textColor = color
            iconColor = color
        } else {
            textColor = Theme.current.textColor
            iconColor = Theme.current.iconColor
        }
        if let background = background { backgroundColor = background }
        setState(state)
    }

    private func setState(_ state: String?) {
        defer { lastState = state }
        guard state != lastState else { return }
        pulse?.invalidate()
        pulse = nil
        button.alphaValue = 1
        switch state {
        case "busy":
            // A slow breath while it works.
            let start = CACurrentMediaTime()
            let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
                let t = CACurrentMediaTime() - start
                self?.button.alphaValue = 0.55 + 0.45 * CGFloat((cos(t * 2 * .pi / 1.6) + 1) / 2)
            }
            RunLoop.main.add(timer, forMode: .common)
            pulse = timer
        case "attention":
            // Three blinks and one tap of the haptic engine, then it stays lit.
            if AppSettings.hapticFeedbackState { HapticFeedback.instance.tap(type: .strong) }
            var blinks = 0
            let timer = Timer(timeInterval: 0.18, repeats: true) { [weak self] timer in
                blinks += 1
                self?.button.alphaValue = blinks % 2 == 0 ? 1 : 0.25
                if blinks >= 6 { self?.button.alphaValue = 1; timer.invalidate() }
            }
            RunLoop.main.add(timer, forMode: .common)
            pulse = timer
        case "done":
            if let view = button { TouchBarMotion.press(view, down: true); DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { TouchBarMotion.press(view, down: false) } }
        default:
            break
        }
    }

    deinit { pulse?.invalidate() }
}

/// {"type": "channel", "id": "deploy", "title": "placeholder"}. Without a placeholder the item is on the bar
/// only while the channel has a value: `toque set vpn On` shows it, `toque clear vpn` or "expires" takes it away.
final class ChannelBarItem: LiveButtonTouchBarItem {
    private let channel: String
    private let channels: Channels
    private let hidesWhenEmpty: Bool
    private var openTarget: String?
    private var expiry: Timer?

    init(identifier: NSTouchBarItem.Identifier, channel: String, placeholder: String, channels: Channels = .shared) {
        self.channel = channel
        self.channels = channels
        hidesWhenEmpty = placeholder.isEmpty
        super.init(identifier: identifier, placeholder: placeholder)
        actions = [ItemAction(trigger: .singleTap) { [weak self] in self?.openChannelTarget() }]
        NotificationCenter.default.addObserver(self, selector: #selector(channelChanged(_:)), name: Channels.changed, object: nil)
        // After the preset's own title, image and colours are applied, so the channel's value wins.
        DispatchQueue.main.async { [weak self] in self?.refresh() }
    }

    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func channelChanged(_ note: Notification) {
        guard (note.object as? String) == channel else { return }
        refresh()
    }

    private func refresh() {
        expiry?.invalidate()
        guard let (value, date) = channels.value(channel) else {
            show(title: nil, icon: nil, color: nil, background: nil, state: nil)
            openTarget = nil
            hidesEmptyOutput = hidesWhenEmpty
            return
        }
        hidesEmptyOutput = false
        show(title: value.title, icon: NSImage.channelIcon(value.icon), color: value.color?.hexColor,
             background: value.background?.hexColor, state: value.state)
        openTarget = value.open
        if let expires = value.expires {
            let left = max(0.1, expires - Date().timeIntervalSince(date))
            let timer = Timer(timeInterval: left, repeats: false) { [weak self] _ in self?.refresh() }
            RunLoop.main.add(timer, forMode: .common)
            expiry = timer
        }
    }

    private func openChannelTarget() {
        guard let target = openTarget else { return }
        Integrations.open(target)
    }
}

enum Integrations {
    /// A URL, a file path, or an app bundle id.
    static func open(_ target: String) {
        if target.contains("://"), let url = URL(string: target) {
            NSWorkspace.shared.open(url)
        } else if target.hasPrefix("/") || target.hasPrefix("~") {
            NSWorkspace.shared.open(URL(fileURLWithPath: NSString(string: target).expandingTildeInPath))
        } else if let app = NSRunningApplication.runningApplications(withBundleIdentifier: target).first {
            app.activate(options: [])
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: target) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    /// Something said to the user: the Palco mascot shouts it; elsewhere it goes to the "toast" channel.
    static let toastNotification = Notification.Name("io.github.jotage0410.toque.toast")

    static func toast(_ text: String, seconds: Double = 4) {
        NotificationCenter.default.post(name: toastNotification, object: nil, userInfo: ["text": text, "seconds": seconds])
        Channels.shared.set("toast", ["title": text, "expires": seconds, "state": "done"])
    }

    // MARK: URL scheme

    /// toque://set?id=deploy&title=OK&icon=checkmark&color=%233CCB7F&state=done&expires=30
    /// toque://clear?id=deploy · toque://toast?text=Hi&seconds=4 · toque://theme?use=palco
    /// toque://reload · toque://ask?prompt=...&input=clipboard&output=bar · toque://bar?show=toggle|on|off
    /// toque://typing?seconds=8&emoji=1 (the typing bar with example words; emoji=1 opens the emoji strip)
    /// toque://app?name=browser&seconds=8 (an app's bar, "browser" or "finder", with example tabs)
    /// toque://holding?key=option&seconds=4 (the preset's layer for a held key, without holding it)
    static func handle(_ url: URL) {
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var query: [String: String] = [:]
        for item in components?.queryItems ?? [] { query[item.name] = item.value ?? "" }
        let command = (url.host ?? url.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        switch command {
        case "set":
            guard let id = query.removeValue(forKey: "id") else { return }
            var fields: [String: Any] = [:]
            for (key, value) in query {
                if ["progress", "expires"].contains(key), let number = Double(value) { fields[key] = number } else { fields[key] = value }
            }
            Channels.shared.set(id, fields)
        case "clear":
            if let id = query["id"] { Channels.shared.clear(id) }
        case "toast":
            toast(query["text"] ?? "", seconds: Double(query["seconds"] ?? "") ?? 4)
        case "theme":
            let name = query["use"].flatMap { $0.isEmpty || $0 == "preset" ? nil : $0 }
            ThemeLibrary.override = name
            TouchBarController.shared.scheduleReload(path: standardConfigPath)
            TouchBarController.shared.bringBackAfterChange()
            (NSApp.delegate as? AppDelegate)?.createMenu()
        case "reload":
            TouchBarController.shared.scheduleReload(path: standardConfigPath)
            TouchBarController.shared.bringBackAfterChange()
        case "bar":
            // The bar on screen; show=on|off|toggle, toggle when missing.
            switch query["show"]?.lowercased() {
            case "on": TouchBarController.shared.setScreenBar(true)
            case "off": TouchBarController.shared.setScreenBar(false)
            default: TouchBarController.shared.toggleScreenBar()
            }
            (NSApp.delegate as? AppDelegate)?.createMenu()
        case "typing":
            // The typing bar for a few seconds, as it looks while typing, without a text field.
            TypingWatcher.shared.preview(seconds: Double(query["seconds"] ?? "") ?? 8)
            if ["1", "true", "on", "yes"].contains(query["emoji"]?.lowercased() ?? "") { TypingSuggestions.shared.showEmojiExample() }
        case "app":
            // An app's bar for a few seconds, as it looks with that app in front.
            AppBars.preview(name: query["name"] ?? "browser", seconds: Double(query["seconds"] ?? "") ?? 8)
        case "holding":
            // The preset's layer for a modifier key for a few seconds, as it looks while the key is held.
            ModifierLayer.shared.preview(key: query["key"] ?? "option", seconds: Double(query["seconds"] ?? "") ?? 4)
        case "customize":
            // The editor window (Customize Touch Bar).
            (NSApp.delegate as? AppDelegate)?.openCustomizer(nil)
        case "ask":
            guard let prompt = query["prompt"] else { return }
            AskClaude.run(prompt: prompt, model: query["model"], input: query["input"] ?? "clipboard",
                          output: query["output"] ?? "bar", channel: query["channel"] ?? "claude-answer")
        default:
            break
        }
    }
}

// MARK: - Claude Code

/// One Claude Code session, as the hook script writes it.
struct ClaudeSession: Decodable {
    var state: String?      // busy, attention, done, idle
    var tool: String?
    var message: String?
    var cwd: String?
    var app: String?        // bundle id of the app the session runs in
    var event: String?
    var updated: Double?    // seconds since 1970
}

/// {"type": "claudeCode"}: the most urgent Claude Code session.
final class ClaudeCodeBarItem: LiveButtonTouchBarItem {
    private var target: String?
    private var lastSummary: String?
    private var clock: Timer?

    init(identifier: NSTouchBarItem.Identifier) {
        super.init(identifier: identifier, placeholder: "Claude")
        actions = [
            ItemAction(trigger: .singleTap) { [weak self] in self?.bringSessionForward() },
            ItemAction(trigger: .longTap) { Self.clearFinished() },
        ]
        NotificationCenter.default.addObserver(self, selector: #selector(channelChanged(_:)), name: Channels.changed, object: nil)
        // "done" fades back to idle after a while even when nothing else changes.
        let clock = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(clock, forMode: .common)
        self.clock = clock
        DispatchQueue.main.async { [weak self] in self?.refresh() }
    }

    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit { clock?.invalidate() }

    @objc private func channelChanged(_ note: Notification) {
        guard let id = note.object as? String, id.hasPrefix("claude-code/") else { return }
        refresh()
    }

    static var sessionsFolder: URL { Channels.shared.folder.appendingPathComponent("claude-code", isDirectory: true) }

    static func sessions() -> [(id: String, session: ClaudeSession)] {
        let files = (try? FileManager.default.contentsOfDirectory(at: sessionsFolder, includingPropertiesForKeys: nil)) ?? []
        let now = Date().timeIntervalSince1970
        return files.compactMap { url in
            guard url.pathExtension == "json", let data = try? Data(contentsOf: url),
                  let session = try? JSONDecoder().decode(ClaudeSession.self, from: data) else { return nil }
            // A session silent for 6 hours is gone (closed terminal, crash): forget it.
            if let updated = session.updated, now - updated > 6 * 3600 {
                try? FileManager.default.removeItem(at: url)
                return nil
            }
            return (url.deletingPathExtension().lastPathComponent, session)
        }
    }

    private static func rank(_ session: ClaudeSession) -> Int {
        let age = Date().timeIntervalSince1970 - (session.updated ?? 0)
        switch session.state {
        case "attention": return 4
        case "busy": return age < 600 ? 3 : 1 // a "busy" with no news for 10 min is probably stuck
        case "done": return age < 60 ? 2 : 0
        default: return 0
        }
    }

    private func refresh() {
        let all = Self.sessions()
        let top = all.max { Self.rank($0.session) < Self.rank($1.session) || (Self.rank($0.session) == Self.rank($1.session) && ($0.session.updated ?? 0) < ($1.session.updated ?? 0)) }
        guard let (_, session) = top, Self.rank(session) > 0 else {
            target = top?.session.app
            let count = all.count
            show(title: count > 1 ? "Claude ·\(count)" : "Claude", icon: NSImage.channelIcon("sparkle"), color: nil, background: nil, state: "idle")
            lastSummary = nil
            return
        }
        target = session.app
        let project = session.cwd.map { URL(fileURLWithPath: $0).lastPathComponent } ?? ""
        let others = all.count > 1 ? " +\(all.count - 1)" : ""
        // "done · project +2", or the word alone when the session has no folder.
        let place = (project + others).trimmingCharacters(in: .whitespaces)
        func tagged(_ word: String) -> String { place.isEmpty ? word : "\(word) · \(place)" }
        let title: String, icon: String, color: NSColor?
        switch session.state {
        case "attention":
            title = tagged(L10n.tr("needs you"))
            icon = "exclamationmark.bubble.fill"
            color = NSColor(srgbRed: 1, green: 0.72, blue: 0.2, alpha: 1)
        case "busy":
            title = tagged(session.tool.map { "\($0)…" } ?? L10n.tr("thinking…"))
            icon = "sparkle"
            color = nil
        default:
            title = tagged(L10n.tr("done"))
            icon = "checkmark.circle.fill"
            color = NSColor(srgbRed: 0.24, green: 0.8, blue: 0.5, alpha: 1)
        }
        show(title: title, icon: NSImage.channelIcon(icon), color: color, background: nil, state: session.state)
        // The mascot (Palco) says it out loud when Claude finishes or needs you.
        let summary = "\(session.state ?? "")|\(project)"
        if summary != lastSummary, session.state == "attention" || session.state == "done" {
            NotificationCenter.default.post(name: Integrations.toastNotification, object: nil,
                                            userInfo: ["text": session.state == "attention" ? L10n.tr("Claude needs you!") : L10n.tr("Claude finished!"), "seconds": 3.0])
        }
        lastSummary = summary
    }

    private func bringSessionForward() {
        if let app = target { Integrations.open(app) }
    }

    /// Long press: forget finished and idle sessions.
    static func clearFinished() {
        for (id, session) in sessions() where session.state != "busy" && session.state != "attention" {
            try? FileManager.default.removeItem(at: sessionsFolder.appendingPathComponent(id + ".json"))
        }
    }
}

// MARK: - Ask Claude

enum AskClaude {
    /// The `claude` command: the usual install places, then a login shell's PATH.
    static let executable: String? = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = ["\(home)/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude", "\(home)/.claude/local/claude"]
        if let found = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) { return found }
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/zsh")
        shell.arguments = ["-lc", "command -v claude"]
        let pipe = Pipe()
        shell.standardOutput = pipe
        try? shell.run()
        shell.waitUntilExit()
        let path = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : path
    }()

    private static let queue = DispatchQueue(label: "toque.ask-claude", qos: .userInitiated, attributes: .concurrent)

    /// Copies the selection (⌘C into the frontmost app), or nil when nothing new reached the clipboard.
    private static func copySelection() -> String? {
        let board = NSPasteboard.general
        let before = board.changeCount
        let source = CGEventSource(stateID: .combinedSessionState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: down) // C
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
        for _ in 0 ..< 20 { // up to 400 ms for the app to answer
            usleep(20000)
            if board.changeCount != before { return board.string(forType: .string) }
        }
        return nil
    }

    private static func pasteOverSelection() {
        let source = CGEventSource(stateID: .combinedSessionState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: down) // V
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }

    /// input: "selection" (⌘C first, the clipboard when nothing is selected), "clipboard" or "none" (the prompt alone).
    /// output: "replace" (⌘V over the selection), "clipboard" or "bar" (the answer also goes to `channel`).
    /// {text} in the prompt is replaced by the input; without it the input goes after the prompt.
    static func run(prompt: String, model: String?, input: String, output: String, channel: String,
                    progress: ((String) -> Void)? = nil, completion: ((String?) -> Void)? = nil) {
        queue.async {
            guard let claude = executable else {
                DispatchQueue.main.async {
                    progress?(L10n.tr("no claude"))
                    Channels.shared.set(channel, ["title": L10n.tr("install Claude Code (claude)"), "icon": "exclamationmark.triangle", "expires": 8])
                    completion?(nil)
                }
                return
            }
            var text = input == "selection" ? copySelection() : nil
            if text == nil, input != "none" { text = NSPasteboard.general.string(forType: .string) }
            let body = text ?? ""
            let fullPrompt = prompt.contains("{text}") ? prompt.replacingOccurrences(of: "{text}", with: body)
                : (body.isEmpty ? prompt : "\(prompt)\n\n\(body)")
            DispatchQueue.main.async {
                progress?(L10n.tr("thinking…"))
                Channels.shared.set(channel, ["title": L10n.tr("Claude is thinking…"), "icon": "sparkle", "state": "busy", "expires": 120])
            }
            let task = Process()
            task.executableURL = URL(fileURLWithPath: claude)
            // Print mode, no tools (it only writes text), nothing saved as a session.
            var arguments = ["-p", fullPrompt, "--tools", "", "--no-session-persistence",
                             "--append-system-prompt", "Answer with the result only: no preamble, no quotes, no markdown unless the input has it."]
            if let model = model, !model.isEmpty { arguments += ["--model", model] }
            task.arguments = arguments
            task.currentDirectoryURL = FileManager.default.temporaryDirectory
            let out = Pipe(), err = Pipe()
            task.standardOutput = out
            task.standardError = err
            task.standardInput = FileHandle.nullDevice
            var answer: String?
            var loginNeeded = false
            do {
                try task.run()
                let killer = DispatchWorkItem { if task.isRunning { task.terminate() } }
                DispatchQueue.global().asyncAfter(deadline: .now() + 120, execute: killer)
                let data = out.fileHandleForReading.readDataToEndOfFile()
                task.waitUntilExit()
                killer.cancel()
                let result = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                answer = task.terminationStatus == 0 && !result.isEmpty ? result : nil
                if answer == nil {
                    let reason = (result + String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)).lowercased()
                    loginNeeded = reason.contains("auth") || reason.contains("login")
                }
            } catch {
                answer = nil
            }
            let reply = answer, askLogin = loginNeeded
            DispatchQueue.main.async {
                guard let answer = reply else {
                    // Localized here, on the main thread, where the language can change.
                    let why = askLogin ? L10n.tr("log in: claude /login") : L10n.tr("Claude did not answer")
                    progress?(L10n.tr("failed"))
                    Channels.shared.set(channel, ["title": why, "icon": "exclamationmark.triangle", "color": "#FFB833", "expires": 10])
                    completion?(nil)
                    return
                }
                let board = NSPasteboard.general
                board.clearContents()
                board.setString(answer, forType: .string)
                if output == "replace" { pasteOverSelection() }
                let oneLine = answer.replacingOccurrences(of: "\n", with: " ")
                Channels.shared.set(channel, ["title": oneLine, "icon": "sparkle", "state": "done", "expires": output == "bar" ? 30 : 10])
                if AppSettings.hapticFeedbackState { HapticFeedback.instance.tap(type: .weak) }
                completion?(answer)
            }
        }
    }
}

/// {"type": "askClaude", "title": "Corrigir", "prompt": "Fix the grammar, keep the language: {text}",
///  "input": "selection", "output": "replace", "model": "haiku"}
final class AskClaudeBarItem: LiveButtonTouchBarItem {
    private let prompt: String
    private let model: String?
    private let input: String
    private let output: String
    private let label: String
    private var running = false

    init(identifier: NSTouchBarItem.Identifier, title: String, prompt: String, model: String?, input: String, output: String) {
        self.prompt = prompt
        self.model = model
        self.input = input
        self.output = output
        label = title
        super.init(identifier: identifier, placeholder: title)
        actions = [ItemAction(trigger: .singleTap) { [weak self] in self?.ask() }]
    }

    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func ask() {
        guard !running else { return }
        running = true
        let icon = image
        AskClaude.run(prompt: prompt, model: model, input: input, output: output, channel: "claude-answer",
                      progress: { [weak self] status in
                          self?.show(title: status, icon: icon, color: nil, background: nil, state: status == L10n.tr("thinking…") ? "busy" : nil)
                      },
                      completion: { [weak self] answer in
                          guard let self = self else { return }
                          self.running = false
                          let shown = answer.map { String($0.replacingOccurrences(of: "\n", with: " ").prefix(40)) } ?? L10n.tr("failed")
                          self.show(title: shown, icon: icon, color: nil, background: nil, state: answer == nil ? nil : "done")
                          DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
                              guard let self = self, !self.running else { return }
                              self.show(title: self.label, icon: icon, color: nil, background: nil, state: nil)
                          }
                      })
    }
}

// MARK: - HTTP JSON

/// {"type": "httpJson", "url": "https://api.github.com/repos/Toxblh/MTMR", "path": "stargazers_count",
///  "format": "★ {value}", "refreshInterval": 300}
final class HTTPJSONBarItem: LiveButtonTouchBarItem {
    private let url: URL?
    private let path: String
    private let format: String
    private let decimals: Int?
    private var timer: Timer?

    init(identifier: NSTouchBarItem.Identifier, url: String, path: String, format: String, decimals: Int?, interval: Double) {
        self.url = URL(string: url)
        self.path = path
        self.format = format
        self.decimals = decimals
        super.init(identifier: identifier, placeholder: "…")
        fetch()
        let timer = Timer(timeInterval: max(10, interval), repeats: true) { [weak self] _ in self?.fetch() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit { timer?.invalidate() }

    private func fetch() {
        guard let url = url else { show(title: "URL?", icon: nil, color: nil, background: nil, state: nil); return }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("Toque (Touch Bar app)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            guard let self = self else { return }
            let value = data.flatMap { try? JSONSerialization.jsonObject(with: $0, options: [.fragmentsAllowed]) }.flatMap { Self.dig($0, self.path) }
            let text = value.map(self.render) ?? "—"
            DispatchQueue.main.async { self.show(title: self.format.replacingOccurrences(of: "{value}", with: text), icon: nil, color: nil, background: nil, state: nil) }
        }.resume()
    }

    private func render(_ value: Any) -> String {
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            if let decimals = decimals {
                formatter.minimumFractionDigits = decimals
                formatter.maximumFractionDigits = decimals
            }
            return formatter.string(from: number) ?? number.stringValue
        }
        return "\(value)"
    }

    /// "a.b[0].c" through dictionaries and arrays.
    static func dig(_ root: Any, _ path: String) -> Any? {
        var current: Any? = root
        let tokens = path.replacingOccurrences(of: "[", with: ".").replacingOccurrences(of: "]", with: "").split(separator: ".")
        for token in tokens {
            if let index = Int(token), let array = current as? [Any] {
                current = index < array.count ? array[index] : nil
            } else {
                current = (current as? [String: Any])?[String(token)]
            }
        }
        return current
    }
}
