//
//  AppDelegate.swift
//  Toque
//
//  Created by Anton Palgunov on 16/03/2018.
//  Copyright © 2018 Anton Palgunov. All rights reserved.
//

import Cocoa
import Combine
import ServiceManagement
import Sparkle
import UniformTypeIdentifiers

@main
class AppDelegate: NSObject, NSApplicationDelegate {
    static func main() {
        // `toque check`: answers in the terminal, without a second Toque on the bar.
        if let status = PresetCheck.run(CommandLine.arguments) { exit(status) }
        _ = NSApplicationMain(CommandLine.argc, CommandLine.unsafeArgv)
    }

    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    var isBlockedApp: Bool = false

    private var fileSystemSource: DispatchSourceFileSystemObject?
    private var themeSubscription: AnyCancellable?

    /// Version found by a background update check that the user hasn't looked at yet (shown in the status menu).
    private var pendingUpdateVersion: String?

    // Sparkle 2 API (the bundled framework is Sparkle 2.10.1). SUUpdater is the deprecated Sparkle 1 compat shim.
    // The controller is created un-started so the settings below are applied before the first scheduled check.
    private lazy var updaterController = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)

    static var hasUpdateFeed: Bool {
        Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil && Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil
    }

    func applicationDidFinishLaunching(_: Notification) {
        // Under XCTest the app only hosts the test bundle: no Touch Bar, no files, no URL scheme.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        // -ToqueWelcomeOnly YES (screenshots, docs): only the welcome window, without taking over the Touch Bar.
        if WelcomeWindowController.isWelcomeOnly {
            L10n.configure()
            WelcomeWindowController.show(dryRun: true)
            return
        }
        // -ToqueSimulateNoTouchBar YES: a Mac without a Touch Bar, next to the installed app (TouchBarHardware).
        let sideBySide = TouchBarHardware.simulatesNone
        if !sideBySide { SupportFolder.importFromMTMR() }
        L10n.configure()
        let showWelcome = WelcomeWindowController.shouldShowAtLaunch && !sideBySide
        // Updates only from our own feed: until Info.plist has SUFeedURL and SUPublicEDKey, Sparkle never
        // starts (the feed and key inherited from MTMR would replace this app with upstream MTMR).
        if Self.hasUpdateFeed {
            updaterController.updater.automaticallyDownloadsUpdates = false
            updaterController.startUpdater()
        }

        // The welcome window asks for Accessibility in its second step, so the system prompt waits for it.
        if !showWelcome, !sideBySide {
            AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeRetainedValue() as NSString: true] as NSDictionary)
        }
        DoNotDisturb.startObserving()

        TouchBarController.shared.setupControlStripPresence()

        if let button = statusItem.button {
            button.image = #imageLiteral(resourceName: "StatusImage")
        }
        createMenu()

        reloadOnDefaultConfigChanged()
        ScreenBarShortcut.install()

        // Integrations: channels/, the `toque` command line tool and the toque:// URL scheme.
        Channels.shared.start()
        if !sideBySide { IntegrationScripts.install() }

        // Themes: examples and schema in themes/, reload when a theme file is saved, keep the menu current.
        if !sideBySide { ThemeLibrary.installExamples() }
        ThemeWatcher.shared.watch(file: TouchBarController.shared.theme.sourceFile)
        themeSubscription = TouchBarController.shared.themeChanges.receive(on: DispatchQueue.main).sink { [weak self] in
            ThemeWatcher.shared.watch(file: TouchBarController.shared.theme.sourceFile)
            self?.createMenu()
        }

        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(updateIsBlockedApp), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(updateIsBlockedApp), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(updateIsBlockedApp), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(languageDidChange(_:)), name: L10n.languageDidChange, object: nil)

        if showWelcome {
            DispatchQueue.main.async { WelcomeWindowController.show() }
        }
    }

    @objc func selectLanguage(_ item: NSMenuItem) {
        guard let raw = item.representedObject as? String, let language = AppLanguage(rawValue: raw) else { return }
        AppSettings.language = language
    }

    @objc private func languageDidChange(_: Notification) {
        createMenu()
    }

    private func languageMenuItem() -> NSMenuItem {
        let submenu = NSMenu()
        for language in AppLanguage.allCases {
            let item = NSMenuItem(title: language.title, action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = language.rawValue
            item.state = AppSettings.language == language ? .on : .off
            submenu.addItem(item)
            if language == .system { submenu.addItem(NSMenuItem.separator()) }
        }
        let item = NSMenuItem(title: NSLocalizedString("Language", bundle: L10n.bundle, comment: "Status menu: app language submenu"), action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }

    func application(_: NSApplication, open urls: [URL]) {
        for url in urls { Integrations.handle(url) }
    }

    func applicationShouldTerminate(_: NSApplication) -> NSApplication.TerminateReply {
        CustomizerWindowController.confirmTermination()
    }

    func applicationWillTerminate(_: Notification) {}

    @objc func updateIsBlockedApp() {
        if let frontmostAppId = TouchBarController.shared.frontmostApplicationIdentifier {
            isBlockedApp = AppSettings.blacklistedAppIds.firstIndex(of: frontmostAppId) != nil
        } else {
            isBlockedApp = false
        }
        createMenu()
    }

    @objc func openCustomizer(_: Any?) {
        CustomizerWindowController.shared.show()
    }

    @objc func openPreferences(_: Any?) {
        let task = Process()
        let appSupportDirectory = NSSearchPathForDirectoriesInDomains(.applicationSupportDirectory, .userDomainMask, true).first!.appending("/Toque")
        let presetPath = appSupportDirectory.appending("/items.json")
        task.launchPath = "/usr/bin/open"
        task.arguments = [presetPath]
        task.launch()
    }

    @objc func toggleControlStrip(_ item: NSMenuItem) {
        item.state = item.state == .on ? .off : .on
        AppSettings.showControlStripState = item.state == .off
        TouchBarController.shared.resetControlStrip()
    }

    @objc func toggleBlackListedApp(_: Any?) {
        if let appIdentifier = TouchBarController.shared.frontmostApplicationIdentifier {
            if let index = TouchBarController.shared.blacklistAppIdentifiers.firstIndex(of: appIdentifier) {
                TouchBarController.shared.blacklistAppIdentifiers.remove(at: index)
            } else {
                TouchBarController.shared.blacklistAppIdentifiers.append(appIdentifier)
            }
            
            AppSettings.blacklistedAppIds = TouchBarController.shared.blacklistAppIdentifiers
            TouchBarController.shared.updateActiveApp()
            updateIsBlockedApp()
        }
    }

    /// "While typing": Toque's typing bar, Apple's suggestions, or the bar as it is (TypingWatcher.swift).
    func whileTypingMenuItem() -> NSMenuItem {
        let item = NSMenuItem(title: NSLocalizedString("While typing", bundle: L10n.bundle, comment: "Status menu: what the bar does while a text field has the focus"), action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        let choices: [(TypingMode, String)] = [
            (.bar, NSLocalizedString("Suggestions and emoji in my theme", bundle: L10n.bundle, comment: "Status menu > While typing: Toque's typing bar")),
            (.system, NSLocalizedString("Apple's suggestions", bundle: L10n.bundle, comment: "Status menu > While typing: Toque steps aside")),
            (.keep, NSLocalizedString("Keep my bar as it is", bundle: L10n.bundle, comment: "Status menu > While typing: nothing changes")),
        ]
        for (mode, title) in choices {
            let choice = NSMenuItem(title: title, action: #selector(chooseWhileTyping(_:)), keyEquivalent: "")
            choice.target = self
            choice.representedObject = mode.rawValue
            choice.state = AppSettings.whileTyping == mode ? .on : .off
            submenu.addItem(choice)
        }
        if AppSettings.whileTyping == .bar && !AXIsProcessTrusted() {
            submenu.addItem(NSMenuItem.separator())
            let allow = NSMenuItem(title: NSLocalizedString("Allow Accessibility to use it…", bundle: L10n.bundle, comment: "Status menu > While typing: the typing bar needs the Accessibility permission"), action: #selector(openAccessibilitySettings(_:)), keyEquivalent: "")
            allow.target = self
            submenu.addItem(allow)
        }
        item.submenu = submenu
        return item
    }

    @objc func chooseWhileTyping(_ item: NSMenuItem) {
        guard let raw = item.representedObject as? String, let mode = TypingMode(rawValue: raw) else { return }
        AppSettings.whileTyping = mode
        TypingWatcher.shared.settingsChanged()
        createMenu()
    }

    @objc func toggleAppBars(_ item: NSMenuItem) {
        item.state = item.state == .on ? .off : .on
        AppSettings.appBars = item.state == .on
        TouchBarController.shared.updateActiveApp()
    }

    @objc func openAccessibilitySettings(_: Any?) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }

    @objc func toggleHapticFeedback(_ item: NSMenuItem) {
        item.state = item.state == .on ? .off : .on
        AppSettings.hapticFeedbackState = item.state == .on
    }

    @objc func toggleMultitouch(_ item: NSMenuItem) {
        item.state = item.state == .on ? .off : .on
        AppSettings.multitouchGestures = item.state == .on
        TouchBarController.shared.basicView?.legacyGesturesEnabled = item.state == .on
    }

    @objc func openPreset(_: Any?) {
        let dialog = NSOpenPanel()

        dialog.title = NSLocalizedString("Choose a items.json file", bundle: L10n.bundle, comment: "Open preset panel title")
        dialog.showsResizeIndicator = true
        dialog.showsHiddenFiles = true
        dialog.canChooseDirectories = false
        dialog.canCreateDirectories = false
        dialog.allowsMultipleSelection = false
        dialog.allowedContentTypes = [UTType.json]
        dialog.directoryURL = NSURL.fileURL(withPath: NSSearchPathForDirectoriesInDomains(.applicationSupportDirectory, .userDomainMask, true).first!.appending("/Toque"), isDirectory: true)

        if dialog.runModal() == .OK, let path = dialog.url?.path {
            TouchBarController.shared.reloadPreset(path: path)
        }
    }

    @objc func toggleStartAtLogin(_: Any?) {
        if #available(macOS 13.0, *) {
            // SMAppService replaces the LSSharedFileList login-item API (macOS 13+).
            let service = SMAppService.mainApp
            do {
                switch service.status {
                case .enabled:
                    try service.unregister()
                case .requiresApproval:
                    // Registered but disabled by the user in System Settings: send them there.
                    SMAppService.openSystemSettingsLoginItems()
                default:
                    try service.register()
                }
            } catch {
                NSLog("Toque: changing launch-at-login failed: \(error)")
            }
        } else {
            // macOS 12 (deployment target): legacy LSSharedFileList controller.
            let controller = LaunchAtLoginController()
            controller.setLaunchAtLogin(!controller.launchAtLogin, for: NSURL.fileURL(withPath: Bundle.main.bundlePath))
        }
        createMenu()
    }

    private var launchAtLoginState: NSControl.StateValue {
        if #available(macOS 13.0, *) {
            switch SMAppService.mainApp.status {
            case .enabled: return .on
            case .requiresApproval: return .mixed
            default: return .off
            }
        }
        return LaunchAtLoginController().launchAtLogin ? .on : .off
    }

    func createMenu() {
        let menu = NSMenu()

        if let version = pendingUpdateVersion {
            let title = String(format: NSLocalizedString("Install Update %@…", bundle: L10n.bundle, comment: "Status menu; %@ = version"), version)
            let update = NSMenuItem(title: title, action: #selector(showPendingUpdate(_:)), keyEquivalent: "")
            update.target = self
            menu.addItem(update)
            menu.addItem(NSMenuItem.separator())
        }

        let startAtLogin = NSMenuItem(title: NSLocalizedString("Start at login", bundle: L10n.bundle, comment: "Status menu"), action: #selector(toggleStartAtLogin(_:)), keyEquivalent: "L")
        startAtLogin.state = launchAtLoginState

        let frontName = NSWorkspace.shared.frontmostApplication?.localizedName ?? NSLocalizedString("this app", bundle: L10n.bundle, comment: "Status menu: no app name")
        let toggleBlackList = NSMenuItem(title: String(format: NSLocalizedString("Use %@'s own Touch Bar", bundle: L10n.bundle, comment: "Status menu; %@ = the app in front"), frontName), action: #selector(toggleBlackListedApp(_:)), keyEquivalent: "B")
        toggleBlackList.state = isBlockedApp ? .on : .off

        let whileTyping = whileTypingMenuItem()

        let appBars = NSMenuItem(title: NSLocalizedString("Apps in my theme", bundle: L10n.bundle, comment: "Status menu: Toque draws the buttons of Chrome, Safari, Finder, Mail and Notes in the bar's theme"), action: #selector(toggleAppBars(_:)), keyEquivalent: "")
        appBars.state = AppSettings.appBars ? .on : .off

        let hideControlStrip = NSMenuItem(title: NSLocalizedString("Hide Control Strip", bundle: L10n.bundle, comment: "Status menu"), action: #selector(toggleControlStrip(_:)), keyEquivalent: "T")
        hideControlStrip.state = AppSettings.showControlStripState ? .off : .on

        let hapticFeedback = NSMenuItem(title: NSLocalizedString("Haptic Feedback", bundle: L10n.bundle, comment: "Status menu"), action: #selector(toggleHapticFeedback(_:)), keyEquivalent: "H")
        hapticFeedback.state = AppSettings.hapticFeedbackState ? .on : .off

        let multitouchGestures = NSMenuItem(title: NSLocalizedString("Volume/Brightness gestures", bundle: L10n.bundle, comment: "Status menu"), action: #selector(toggleMultitouch(_:)), keyEquivalent: "")
        multitouchGestures.state = AppSettings.multitouchGestures ? .on : .off

        let settingSeparator = NSMenuItem(title: NSLocalizedString("Settings", bundle: L10n.bundle, comment: "Status menu section header"), action: nil, keyEquivalent: "")
        settingSeparator.isEnabled = false

        menu.addItem(withTitle: NSLocalizedString("Customize Touch Bar…", bundle: L10n.bundle, comment: "Status menu"), action: #selector(openCustomizer(_:)), keyEquivalent: ",")
        screenBarMenuItems().forEach(menu.addItem)
        menu.addItem(withTitle: NSLocalizedString("Edit Preset File…", bundle: L10n.bundle, comment: "Status menu"), action: #selector(openPreferences(_:)), keyEquivalent: "")
        menu.addItem(withTitle: NSLocalizedString("Open preset", bundle: L10n.bundle, comment: "Status menu"), action: #selector(openPreset(_:)), keyEquivalent: "O")
        menu.addItem(presetsMenuItem())
        menu.addItem(themeMenuItem())
        menu.addItem(claudeMenuItem())
        if Self.hasUpdateFeed {
            menu.addItem(withTitle: NSLocalizedString("Check for Updates...", bundle: L10n.bundle, comment: "Status menu"), action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "").target = updaterController
        }

        menu.addItem(NSMenuItem.separator())
        menu.addItem(settingSeparator)
        menu.addItem(hapticFeedback)
        menu.addItem(hideControlStrip)
        menu.addItem(toggleBlackList)
        menu.addItem(whileTyping)
        menu.addItem(appBars)
        menu.addItem(startAtLogin)
        menu.addItem(multitouchGestures)
        menu.addItem(languageMenuItem())
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: NSLocalizedString("Welcome…", bundle: L10n.bundle, comment: "Status menu: opens the welcome window again"), action: #selector(openWelcome(_:)), keyEquivalent: "")
        menu.addItem(withTitle: NSLocalizedString("Quit", bundle: L10n.bundle, comment: "Status menu"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    func reloadOnDefaultConfigChanged() {
        let file = NSURL.fileURL(withPath: standardConfigPath)

        let fd = open(file.path, O_EVTONLY)

        fileSystemSource = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: DispatchQueue(label: "DefaultConfigChanged"))

        fileSystemSource?.setEventHandler(handler: {
            print("Config changed, reloading...")
            DispatchQueue.main.async {
                TouchBarController.shared.scheduleReload(path: file.path)
            }
        })

        fileSystemSource?.setCancelHandler(handler: {
            close(fd)
        })

        fileSystemSource?.resume()
    }
}

extension AppDelegate: SPUUpdaterDelegate {
    // Toque is a menu-bar (LSUIElement) app. When a *background* check finds an update, Sparkle 2.1 tries to
    // activate the app and otherwise waits for it to become active before showing its window. Modern macOS
    // refuses activation that isn't triggered by the user, so the window would never appear. Surface the
    // update in the status menu instead; clicking it is a user action, so activation is allowed there.
    func updater(_: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        pendingUpdateVersion = item.displayVersionString
        createMenu()
    }

    func updaterDidNotFindUpdate(_: SPUUpdater) {
        guard pendingUpdateVersion != nil else { return }
        pendingUpdateVersion = nil
        createMenu()
    }

    @objc func showPendingUpdate(_ sender: Any?) {
        pendingUpdateVersion = nil
        createMenu()
        NSApp.activate(ignoringOtherApps: true)
        updaterController.checkForUpdates(sender)
    }
}
