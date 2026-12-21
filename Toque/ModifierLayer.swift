import AppKit

/// `"holding"`: a layer of the bar that takes its place while a modifier key is held, like the keyboard's own
/// second meaning of each key. The layer comes up once the key has been held alone for a moment, so a quick ⌘C
/// never makes the bar blink, and it never comes up for a hold that pressed a key or clicked: holding ⇧ to type
/// capitals, or ⌘ to click several files, leaves the bar as it is. It goes as soon as the key is let go.
///
/// Nothing is watched unless the preset has a layer. With the Accessibility permission (asked for the typing
/// bar) the modifier keys arrive as events; without it their state is read ten times a second.
final class ModifierLayer {
    static let shared = ModifierLayer()

    /// How long a modifier is held alone before its layer comes up.
    static let delay: TimeInterval = 0.3
    /// `"holding": "keep"`: on the bar in every layer and without one (Escape, the Control Strip button).
    static let keep = "keep"

    private static let flags: [(name: String, flag: NSEvent.ModifierFlags)] =
        [("command", .command), ("option", .option), ("control", .control), ("shift", .shift)]
    private static let aliases = ["cmd": "command", "alt": "option", "alternate": "option", "opt": "option", "ctrl": "control"]
    private static let watchedInput: [CGEventType] = [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]

    /// The key a preset's value names, spelled as the actions spell modifiers ("option", or its "alternate"),
    /// or "keep"; nil for anything else, and the item then stays in the normal bar.
    static func canonical(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespaces).lowercased(), !value.isEmpty else { return nil }
        if value == keep { return keep }
        let name = aliases[value] ?? value
        return flags.contains { $0.name == name } ? name : nil
    }

    /// The layer a set of held keys asks for: exactly one modifier, and one the preset has a layer for. ⌘⇧
    /// held together (on the way to ⌘⇧4) is no layer.
    static func layer(for modifiers: NSEvent.ModifierFlags, watched: Set<String>) -> String? {
        let held = flags.filter { modifiers.contains($0.flag) }
        guard held.count == 1, let name = held.first?.name, watched.contains(name) else { return nil }
        return name
    }

    /// Whether an item is on the bar with `layer` up (nil: no key held).
    static func shows(holding: String?, layer: String?) -> Bool {
        let holding = canonical(holding)
        return holding == keep || holding == layer
    }

    /// The layer on the bar: a previewed one, else the held key's.
    var current: String? { previewing ?? held }
    /// Called on the main queue when `current` changes.
    var onChange: (() -> Void)?

    /// The keys the preset has a layer for; watching starts with the first and stops without any.
    var watched: Set<String> = [] {
        didSet {
            guard watched != oldValue else { return }
            watched.isEmpty ? stop() : start()
        }
    }

    private var held: String?
    private var candidate: String?
    private var candidateSince: TimeInterval = 0
    private var inputAtPress: UInt32 = 0
    private var used = false
    private var monitors: [Any] = []
    private var timer: Timer?
    private var previewing: String?
    private var previewEnd: DispatchWorkItem?

    /// `toque://holding?key=option&seconds=4`: the preset's layer for a few seconds, without holding the key, to
    /// check how it looks.
    func preview(key: String, seconds: Double) {
        // A key the preset has no layer for would empty the bar.
        guard let name = Self.canonical(key), watched.contains(name) else { return }
        previewEnd?.cancel()
        previewing = name
        onChange?()
        let end = DispatchWorkItem { [weak self] in
            self?.previewing = nil
            self?.onChange?()
        }
        previewEnd = end
        DispatchQueue.main.asyncAfter(deadline: .now() + min(max(seconds, 1), 60), execute: end)
    }

    private func start() {
        stop()
        if AXIsProcessTrusted() {
            let handler: (NSEvent) -> Void = { [weak self] event in self?.read(event.modifierFlags) }
            if let global = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: handler) { monitors.append(global) }
            if let local = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: { event in handler(event); return event }) {
                monitors.append(local)
            }
        } else {
            schedule(every: 0.1)
        }
    }

    private func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        timer?.invalidate()
        timer = nil
        candidate = nil
        set(nil)
    }

    /// The timer runs always without the permission, and with it only while a modifier is down, to see the
    /// moment pass and any key pressed under it.
    private func schedule(every interval: TimeInterval) {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.read(NSEvent.modifierFlags) }
        timer.tolerance = interval / 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func read(_ modifiers: NSEvent.ModifierFlags) {
        let name = Self.layer(for: modifiers, watched: watched)
        let now = ProcessInfo.processInfo.systemUptime
        if name != candidate {
            candidate = name
            candidateSince = now
            inputAtPress = Self.inputCount()
            used = false
        }
        guard name != nil else {
            if !monitors.isEmpty { timer?.invalidate(); timer = nil }
            set(nil)
            return
        }
        if !monitors.isEmpty { schedule(every: 0.05) }
        if Self.inputCount() != inputAtPress { used = true }
        set(Self.layerUp(heldFor: now - candidateSince, used: used) ? name : nil)
    }

    /// The layer is up after `delay` of the key held alone, and stays down for a hold that pressed a key or clicked.
    static func layerUp(heldFor: TimeInterval, used: Bool) -> Bool {
        !used && heldFor >= delay
    }

    private static func inputCount() -> UInt32 {
        watchedInput.reduce(UInt32(0)) { $0 &+ CGEventSource.counterForEventType(.combinedSessionState, eventType: $1) }
    }

    private func set(_ layer: String?) {
        guard layer != held else { return }
        held = layer
        if previewing == nil { onChange?() }
    }
}
