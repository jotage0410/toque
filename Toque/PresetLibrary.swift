// Starting bars shipped inside the app (Toque/Presets/*.json, copied as a folder into the bundle).
//
// The welcome window offers them on the first launch and the status menu's Presets submenu applies one at any
// time. Applying never loses a bar: whatever is in items.json is first copied to
// items.backup-YYYY-MM-DD-HHmm.json next to it (with -2, -3... when that name is taken).

import AppKit

enum BuiltInPreset: String, CaseIterable, Identifiable {
    case essential
    case developer
    case media

    var id: String { rawValue }

    var title: String {
        switch self {
        case .essential: return L10n.tr("Essential")
        case .developer: return L10n.tr("Developer")
        case .media: return L10n.tr("Media")
        }
    }

    var summary: String {
        switch self {
        case .essential: return L10n.tr("Brightness, Do Not Disturb, media keys, volume, battery and clock.")
        case .developer: return L10n.tr("Claude Code status, a CI channel and Ask Claude buttons.")
        case .media: return L10n.tr("What is playing, track controls and a volume slider.")
        }
    }

    /// The preset file in the app bundle (Contents/Resources/Presets/<name>.json).
    var url: URL? { Self.bundle.url(forResource: rawValue, withExtension: "json", subdirectory: "Presets") }

    var data: Data? { url.flatMap { try? Data(contentsOf: $0) } }

    /// The bundle holding the Presets folder; the app's own unless a test points it elsewhere.
    static var bundle: Bundle = .main
}

enum PresetInstaller {
    /// "items.backup-2026-12-19-1430.json" for a preset file named items.json.
    static func backupName(for target: URL, date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        let base = target.deletingPathExtension().lastPathComponent
        return "\(base).backup-\(formatter.string(from: date)).json"
    }

    /// Where the current file would be kept: the dated name, or the first free "-2", "-3"... variant of it.
    static func backupURL(for target: URL, date: Date) -> URL {
        let folder = target.deletingLastPathComponent()
        let name = backupName(for: target, date: date)
        var candidate = folder.appendingPathComponent(name)
        var counter = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            counter += 1
            candidate = folder.appendingPathComponent(name.replacingOccurrences(of: ".json", with: "-\(counter).json"))
        }
        return candidate
    }

    /// Writes `data` to `target`. A different file already there is copied to a backup first; the backup's URL is
    /// returned (nil when there was nothing to keep). The file is rewritten in place so the watcher on items.json
    /// keeps working.
    @discardableResult
    static func install(_ data: Data, at target: URL, date: Date = Date()) throws -> URL? {
        let fm = FileManager.default
        try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        var backup: URL?
        if fm.fileExists(atPath: target.path) {
            // A file that cannot be read is not overwritten either.
            let current = try Data(contentsOf: target)
            guard current != data else { return nil }
            let url = backupURL(for: target, date: date)
            try current.write(to: url, options: .withoutOverwriting)
            backup = url
        }
        try data.write(to: target)
        return backup
    }
}

extension BuiltInPreset {
    /// Replaces items.json with this preset (keeping a backup) and reloads the bar. Returns the backup, if any.
    @discardableResult
    func apply() throws -> URL? {
        guard let data = data else { throw CocoaError(.fileNoSuchFile) }
        let backup = try PresetInstaller.install(data, at: URL(fileURLWithPath: standardConfigPath))
        TouchBarController.shared.scheduleReload(path: standardConfigPath)
        return backup
    }
}

// MARK: - Status menu

extension AppDelegate {
    func presetsMenuItem() -> NSMenuItem {
        let submenu = NSMenu()
        for preset in BuiltInPreset.allCases where preset.url != nil {
            let item = NSMenuItem(title: preset.title, action: #selector(pickBuiltInPreset(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset.rawValue
            item.toolTip = preset.summary
            submenu.addItem(item)
        }
        let item = NSMenuItem(title: NSLocalizedString("Presets", bundle: L10n.bundle, comment: "Status menu: built-in presets submenu"), action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }

    /// Asks first, then applies the preset with its own theme (a theme picked in the Theme menu is cleared so the
    /// preset looks as designed; it can be picked again right after).
    @objc func pickBuiltInPreset(_ item: NSMenuItem) {
        guard let raw = item.representedObject as? String, let preset = BuiltInPreset(rawValue: raw) else { return }
        let target = URL(fileURLWithPath: standardConfigPath)
        let alert = NSAlert()
        alert.messageText = String(format: NSLocalizedString("Replace your bar with “%@”?", bundle: L10n.bundle, comment: "Apply preset alert; %@ = preset name"), preset.title)
        if FileManager.default.fileExists(atPath: target.path) {
            let backup = PresetInstaller.backupURL(for: target, date: Date()).lastPathComponent
            alert.informativeText = String(format: NSLocalizedString("Your current bar is saved first as %@ in the Toque folder.", bundle: L10n.bundle, comment: "Apply preset alert; %@ = backup file name"), backup)
        }
        alert.addButton(withTitle: NSLocalizedString("Replace", bundle: L10n.bundle, comment: "Apply preset alert button"))
        alert.addButton(withTitle: NSLocalizedString("Cancel", bundle: L10n.bundle, comment: "Alert button"))
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try preset.apply()
            ThemeLibrary.override = nil
            createMenu()
        } catch {
            let failure = NSAlert()
            failure.messageText = NSLocalizedString("The preset could not be applied.", bundle: L10n.bundle, comment: "Apply preset error")
            failure.informativeText = error.localizedDescription
            failure.runModal()
        }
    }
}
