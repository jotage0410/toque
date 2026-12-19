// The welcome window: what Toque is, the Accessibility permission and a starting bar, in three short steps.
//
// It opens by itself once (the first launch, `shownKey`) and again from the status menu (Welcome…). Never under
// XCTest: AppDelegate returns before showing it. Launch arguments for documentation and screenshots:
//   -ToqueShowWelcome YES   open it at launch even if it was shown before
//   -ToqueWelcomeOnly YES   open only this window: no Touch Bar, no URL scheme, nothing written; closing quits
//   -ToqueWelcomeStep 3     start at a step (1-3)

import AppKit
import ApplicationServices
import Combine
import SwiftUI

final class WelcomeModel: ObservableObject {
    enum Step: Int, CaseIterable {
        case intro, access, bar
    }

    enum StartingBar: Hashable, Identifiable {
        case keep
        case preset(BuiltInPreset)
        var id: String { if case let .preset(preset) = self { return preset.rawValue } else { return "keep" } }
    }

    @Published var step: Step
    @Published private(set) var trusted = AXIsProcessTrusted()
    @Published var bar: StartingBar
    /// The theme picked in the Theme menu; nil uses the bar's own theme.
    @Published var theme: String?

    /// Only shows: nothing is applied, nothing is asked from macOS.
    let dryRun: Bool
    let hasOwnBar: Bool
    let importedFromMTMR: Bool
    private let ownData: Data?
    private let ownItems: [PresetItem]
    private let presetItems: [BuiltInPreset: [PresetItem]]
    private var trustTimer: Timer?
    private var askedForTrust = false

    var onClose: () -> Void = {}

    /// Themes offered in the last step, in this order (the user's current theme is added when it is another one).
    static let suggestedThemes = ["classic", "midnight", "elastica", "neon", "paper"]

    init(dryRun: Bool, step: Step = .intro, importedFromMTMR: Bool = SupportFolder.importedFromMTMR) {
        self.dryRun = dryRun
        self.step = step
        self.importedFromMTMR = importedFromMTMR
        let current = try? Data(contentsOf: URL(fileURLWithPath: standardConfigPath))
        let factory = Bundle.main.url(forResource: "defaultPreset", withExtension: "json").flatMap { try? Data(contentsOf: $0) }
        ownData = current
        ownItems = BarSketch.items(from: current)
        // The factory default that TouchBarController writes when there is no file is not "your bar".
        hasOwnBar = current != nil && current != factory && !ownItems.isEmpty
        var parsed: [BuiltInPreset: [PresetItem]] = [:]
        for preset in BuiltInPreset.allCases { parsed[preset] = BarSketch.items(from: preset.data) }
        presetItems = parsed
        bar = hasOwnBar ? .keep : .preset(.essential)
        theme = ThemeLibrary.override
    }

    // MARK: Choices

    var barChoices: [StartingBar] {
        (hasOwnBar ? [.keep] : []) + BuiltInPreset.allCases.filter { presetItems[$0]?.isEmpty == false }.map { .preset($0) }
    }

    func title(of bar: StartingBar) -> String {
        switch bar {
        case .keep: return L10n.tr("Keep my bar")
        case let .preset(preset): return preset.title
        }
    }

    func summary(of bar: StartingBar) -> String {
        switch bar {
        case .keep: return importedFromMTMR ? L10n.tr("Your MTMR bar, imported as it was.") : L10n.tr("The bar you have now, unchanged.")
        case let .preset(preset): return preset.summary
        }
    }

    func items(of bar: StartingBar) -> [PresetItem] {
        switch bar {
        case .keep: return ownItems
        case let .preset(preset): return presetItems[preset] ?? []
        }
    }

    /// nil first ("From Preset"), then the suggested themes, then the current one if it is not among them.
    var themeChoices: [String?] {
        var names = Self.suggestedThemes.filter { ThemeLibrary.load($0) != nil }
        if let current = ThemeLibrary.override, !names.contains(current), ThemeLibrary.load(current) != nil { names.append(current) }
        return [nil] + names
    }

    func themeTitle(_ name: String?) -> String {
        guard let name = name else { return L10n.tr("From Preset") }
        return ThemeLibrary.load(name)?["name"] as? String ?? name
    }

    func sketchTheme(_ name: String?) -> BarSketchTheme {
        BarSketchTheme.resolve(items: items(of: bar), override: name)
    }

    var previewItems: [PresetItem] { items(of: bar) }
    var previewTheme: BarSketchTheme { BarSketchTheme.resolve(items: previewItems, override: theme) }

    /// What finishing will do to the files, in one line.
    var changeNote: String {
        if case let .preset(preset) = bar, let current = ownData, current != preset.data {
            let backup = PresetInstaller.backupURL(for: URL(fileURLWithPath: standardConfigPath), date: Date()).lastPathComponent
            return String(format: NSLocalizedString("Your current bar will be saved as %@ first.", bundle: L10n.bundle, comment: "Welcome, last step; %@ = backup file name"), backup)
        }
        if case .keep = bar, theme != ThemeLibrary.override {
            return NSLocalizedString("Only the theme changes; your items stay as they are.", bundle: L10n.bundle, comment: "Welcome, last step")
        }
        return NSLocalizedString("Nothing on your bar changes.", bundle: L10n.bundle, comment: "Welcome, last step")
    }

    // MARK: Accessibility

    func startWatchingTrust() {
        guard trustTimer == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.refreshTrust() }
        RunLoop.main.add(timer, forMode: .common)
        trustTimer = timer
    }

    func stopWatchingTrust() {
        trustTimer?.invalidate()
        trustTimer = nil
    }

    func refreshTrust() {
        let now = AXIsProcessTrusted()
        if now != trusted { trusted = now }
    }

    /// Lists Toque in the Accessibility pane (the first time, through the system prompt) and opens the pane.
    func openAccessibilitySettings() {
        guard !dryRun else { return }
        if !askedForTrust {
            askedForTrust = true
            AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Finishing

    /// Applies the chosen bar (keeping a backup of the current one) and theme, then closes.
    func finish() {
        if !dryRun {
            do {
                if case let .preset(preset) = bar { try preset.apply() }
                if theme != ThemeLibrary.override {
                    ThemeLibrary.override = theme
                    TouchBarController.shared.scheduleReload(path: standardConfigPath)
                }
            } catch {
                let alert = NSAlert()
                alert.messageText = NSLocalizedString("The preset could not be applied.", bundle: L10n.bundle, comment: "Apply preset error")
                alert.informativeText = error.localizedDescription
                alert.runModal()
                return
            }
        }
        onClose()
    }
}

final class WelcomeWindowController: NSWindowController, NSWindowDelegate {
    static let shownKey = "io.github.jotage0410.toque.welcome.shown"
    private static var current: WelcomeWindowController?

    static var isWelcomeOnly: Bool { UserDefaults.standard.bool(forKey: "ToqueWelcomeOnly") }
    static var shouldShowAtLaunch: Bool {
        UserDefaults.standard.bool(forKey: "ToqueShowWelcome") || !UserDefaults.standard.bool(forKey: shownKey)
    }

    private let model: WelcomeModel
    private var languageObserver: AnyCancellable?

    /// Shows the window (or brings the open one forward). Showing it outside a dry run counts as "shown".
    static func show(dryRun: Bool = false) {
        if let current = current {
            current.present()
            return
        }
        let requested = UserDefaults.standard.integer(forKey: "ToqueWelcomeStep")
        let step = WelcomeModel.Step(rawValue: requested - 1) ?? .intro
        let controller = WelcomeWindowController(model: WelcomeModel(dryRun: dryRun, step: step))
        current = controller
        if !dryRun { UserDefaults.standard.set(true, forKey: shownKey) }
        controller.present()
        if dryRun, let number = controller.window?.windowNumber {
            FileHandle.standardError.write(Data("ToqueWelcomeWindow \(number)\n".utf8))
        }
    }

    private init(model: WelcomeModel) {
        self.model = model
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: WelcomeView.size.width, height: WelcomeView.size.height),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
        model.onClose = { [weak self] in self?.close() }
        installContent()
        window.center()
        languageObserver = NotificationCenter.default.publisher(for: L10n.languageDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.installContent() }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) is not supported") }

    private func installContent() {
        window?.title = NSLocalizedString("Welcome to Toque", bundle: L10n.bundle, comment: "Welcome window title")
        window?.contentViewController = NSHostingController(rootView: WelcomeView(model: model).appLocalized())
    }

    private func present() {
        model.refreshTrust()
        model.startWatchingTrust()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_: Notification) {
        model.stopWatchingTrust()
        Self.current = nil
        if model.dryRun { NSApp.terminate(nil) }
    }
}

extension AppDelegate {
    @objc func openWelcome(_: Any?) {
        WelcomeWindowController.show()
    }
}
