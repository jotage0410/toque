// The screen bar in the status menu, in the bar's own right-click menu, and its keyboard shortcut.

import AppKit

enum ScreenBarShortcut {
    private static var hotKey: GlobalHotKey?

    /// ⌃⌥⌘T shows and hides the bar on screen, whatever app is in front.
    static func install() {
        guard hotKey == nil else { return }
        hotKey = GlobalHotKey(keyCode: GlobalHotKey.screenBarKeyCode, modifiers: GlobalHotKey.screenBarModifiers) {
            TouchBarController.shared.toggleScreenBar()
            (NSApp.delegate as? AppDelegate)?.createMenu()
        }
    }
}

extension AppDelegate {
    /// "Show Bar on Screen" (with the shortcut shown) and the submenu of its options.
    func screenBarMenuItems() -> [NSMenuItem] {
        let show = NSMenuItem(title: NSLocalizedString("Show Bar on Screen", bundle: L10n.bundle, comment: "Status menu: the bar in a panel above the Dock"),
                              action: #selector(toggleScreenBar(_:)), keyEquivalent: "t")
        show.keyEquivalentModifierMask = [.control, .option, .command]
        show.target = self
        show.state = TouchBarController.shared.isScreenBarShown ? .on : .off

        let options = NSMenuItem(title: NSLocalizedString("Screen Bar Options", bundle: L10n.bundle, comment: "Status menu: submenu with the size and place of the bar on screen"),
                                 action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        screenBarOptionItems().forEach(submenu.addItem)
        options.submenu = submenu
        return [show, options]
    }

    /// Right click on the bar on screen.
    func screenBarContextMenu() -> NSMenu {
        let menu = NSMenu()
        let hide = NSMenuItem(title: NSLocalizedString("Hide Bar", bundle: L10n.bundle, comment: "Right-click menu of the bar on screen"),
                              action: #selector(hideScreenBar(_:)), keyEquivalent: "")
        hide.target = self
        menu.addItem(hide)
        menu.addItem(NSMenuItem.separator())
        screenBarOptionItems().forEach(menu.addItem)
        menu.addItem(NSMenuItem.separator())
        let customize = NSMenuItem(title: NSLocalizedString("Customize Touch Bar…", bundle: L10n.bundle, comment: "Status menu"),
                                   action: #selector(openCustomizer(_:)), keyEquivalent: "")
        customize.target = self
        menu.addItem(customize)
        return menu
    }

    private func screenBarOptionItems() -> [NSMenuItem] {
        var items: [NSMenuItem] = []
        let size = NSMenuItem(title: NSLocalizedString("Size", bundle: L10n.bundle, comment: "Screen bar menu: section header above 85%, 100%..."),
                              action: nil, keyEquivalent: "")
        size.isEnabled = false
        items.append(size)
        for scale in ScreenBarSettings.sizes {
            let item = NSMenuItem(title: "\(Int((scale * 100).rounded()))%", action: #selector(setScreenBarSize(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = Double(scale)
            item.state = ScreenBarSettings.scale == scale ? .on : .off
            item.indentationLevel = 1
            items.append(item)
        }
        items.append(NSMenuItem.separator())
        let positions: [(ScreenBarPosition, String)] = [
            (.bottom, NSLocalizedString("Bottom of the Screen", bundle: L10n.bundle, comment: "Screen bar menu: the bar sits above the Dock")),
            (.top, NSLocalizedString("Top of the Screen", bundle: L10n.bundle, comment: "Screen bar menu: the bar sits below the menu bar")),
        ]
        for (position, title) in positions {
            let item = NSMenuItem(title: title, action: #selector(setScreenBarPosition(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = position.rawValue
            item.state = ScreenBarSettings.position == position ? .on : .off
            items.append(item)
        }
        let autoHide = NSMenuItem(title: NSLocalizedString("Hide Automatically", bundle: L10n.bundle, comment: "Screen bar menu: hides like the Dock, comes back at the screen edge"),
                                  action: #selector(toggleScreenBarAutoHide(_:)), keyEquivalent: "")
        autoHide.target = self
        autoHide.state = ScreenBarSettings.hidesAutomatically ? .on : .off
        items.append(autoHide)
        return items
    }

    @objc func toggleScreenBar(_: Any?) {
        TouchBarController.shared.toggleScreenBar()
        createMenu()
    }

    @objc func hideScreenBar(_: Any?) {
        TouchBarController.shared.setScreenBar(false)
        createMenu()
    }

    @objc func setScreenBarSize(_ item: NSMenuItem) {
        guard let scale = item.representedObject as? Double else { return }
        ScreenBarSettings.scale = CGFloat(scale)
        ScreenBarController.shared.settingsChanged()
        createMenu()
    }

    @objc func setScreenBarPosition(_ item: NSMenuItem) {
        guard let raw = item.representedObject as? String, let position = ScreenBarPosition(rawValue: raw) else { return }
        ScreenBarSettings.position = position
        ScreenBarController.shared.settingsChanged()
        createMenu()
    }

    @objc func toggleScreenBarAutoHide(_: Any?) {
        ScreenBarSettings.hidesAutomatically.toggle()
        ScreenBarController.shared.settingsChanged()
        createMenu()
    }
}
