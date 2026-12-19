// Theme files: a theme is a small JSON file anyone can copy, recolour and share.
//
// A theme file holds the same keys as the `theme` item of a preset. The preset points at it with
// `{"type": "theme", "use": "palco"}`; keys written on the item itself win over the file, so a preset can
// borrow a theme and change one colour. Names are looked up in <support>/themes/ first (the user's own
// themes, which may also override a factory theme of the same name), then in the factory themes below.
// Saving a theme file reloads the bar (AppDelegate watches the folder), and the status menu can switch
// themes without touching the preset.

import AppKit

enum ThemeLibrary {
    /// <support>/themes: the user's themes. Factory themes are copied to themes/examples on every launch,
    /// next to theme.schema.json, so there is always something to copy and editors can autocomplete.
    static var folder: URL { URL(fileURLWithPath: appSupportDirectory).appendingPathComponent("themes", isDirectory: true) }
    static var examplesFolder: URL { folder.appendingPathComponent("examples", isDirectory: true) }

    /// Chosen in the status menu (or with `<scheme>://theme?use=name`): wins over the preset's theme file.
    static var override: String? {
        get { UserDefaults.standard.string(forKey: "io.github.jotage0410.toque.settings.themeOverride") }
        set { UserDefaults.standard.set(newValue, forKey: "io.github.jotage0410.toque.settings.themeOverride") }
    }

    struct Entry {
        let name: String
        let title: String
        let isFactory: Bool
    }

    /// Factory themes first (in a fixed order), then the user's, by name.
    static var all: [Entry] {
        var entries = factoryOrder.compactMap { name -> Entry? in
            guard let dict = factory[name].flatMap(parse) else { return nil }
            return Entry(name: name, title: dict["name"] as? String ?? name, isFactory: true)
        }
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where file.pathExtension == "json" {
            let name = file.deletingPathExtension().lastPathComponent
            guard name != "theme.schema", let dict = (try? Data(contentsOf: file)).flatMap(parse) else { continue }
            entries.removeAll { $0.name == name }
            entries.append(Entry(name: name, title: dict["name"] as? String ?? name, isFactory: false))
        }
        return entries
    }

    /// The theme's keys, or nil when there is no such theme (or it is not valid JSON).
    static func load(_ reference: String) -> [String: Any]? {
        if let url = fileURL(for: reference) {
            return (try? Data(contentsOf: url)).flatMap(parse)
        }
        return factory[reference].flatMap(parse)
    }

    /// The file a reference points at, when it is a file: a path (absolute, ~ or relative to <support>), or
    /// a name in themes/.
    static func fileURL(for reference: String) -> URL? {
        let expanded = NSString(string: reference).expandingTildeInPath
        var candidates: [URL] = []
        if expanded.hasPrefix("/") {
            candidates.append(URL(fileURLWithPath: expanded))
        } else if reference.hasSuffix(".json") || reference.contains("/") {
            candidates.append(URL(fileURLWithPath: appSupportDirectory).appendingPathComponent(reference))
            candidates.append(folder.appendingPathComponent(reference))
        } else {
            candidates.append(folder.appendingPathComponent(reference + ".json"))
        }
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    private static func parse(_ text: String) -> [String: Any]? { parse(Data(text.utf8)) }

    private static func parse(_ data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data, options: [.json5Allowed])) as? [String: Any]
    }

    /// Writes the factory themes, the schema and a short read-me into themes/ (examples are overwritten,
    /// the user's own files never are).
    static func installExamples() {
        let fm = FileManager.default
        try? fm.createDirectory(at: examplesFolder, withIntermediateDirectories: true)
        for name in factoryOrder {
            guard let text = factory[name] else { continue }
            let withSchema = text.replacingOccurrences(of: "{\n", with: "{\n  \"$schema\": \"../theme.schema.json\",\n", options: [.anchored])
            try? withSchema.write(to: examplesFolder.appendingPathComponent(name + ".json"), atomically: true, encoding: .utf8)
        }
        try? schema.write(to: folder.appendingPathComponent("theme.schema.json"), atomically: true, encoding: .utf8)
        try? readMe.write(to: folder.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
    }

    // MARK: Factory themes

    static let factoryOrder = ["classic", "midnight", "elastica", "palco", "palco-night", "neon", "paper"]

    static let factory: [String: String] = [
        "classic": """
        {
          "name": "Classic",
          "description": "The system look: dark bar, rounded grey buttons, no motion.",
          "background": "#000000",
          "buttonBackground": "#3A3A3C",
          "textColor": "#FFFFFF",
          "iconColor": "#FFFFFF",
          "cornerRadius": 7,
          "motion": "standard"
        }
        """,
        "midnight": """
        {
          "name": "Midnight",
          "description": "Deep blue glass with a thin outline and a cyan highlight.",
          "background": "#0B1020",
          "textColor": "#DCE6FF",
          "iconColor": "#DCE6FF",
          "borderColor": "#3D5AFE",
          "borderWidth": 1,
          "cornerRadius": 9,
          "accentColor": "#4DD0E1",
          "trackColor": "#4DD0E1",
          "trackBackground": "#1C2440",
          "pattern": "dots",
          "patternOpacity": 0.12,
          "patternSpacing": 8,
          "motion": "standard"
        }
        """,
        "elastica": """
        {
          "name": "Elástica",
          "description": "Jelly buttons: they squash under the finger, a ripple runs through the neighbours, groups drop in and bounce.",
          "background": "#0C2B21",
          "textColor": "#F6F8F1",
          "iconColor": "#F6F8F1",
          "borderColor": "#F6F8F1",
          "borderWidth": 1.6,
          "cornerRadius": 15,
          "accentColor": "#FFE14A",
          "trackColor": "#FFE14A",
          "trackBackground": "#24503F",
          "motion": "elastica"
        }
        """,
        "palco": """
        {
          "name": "Palco",
          "description": "Squared paper, a marker highlight under the finger, mango stamps and a mascot living in the middle (add {\\"type\\": \\"palco\\"}).",
          "background": "#F6F8F1",
          "textColor": "#0C2B21",
          "iconColor": "#0C2B21",
          "accentColor": "#FFE14A",
          "stampColor": "#FF7A2F",
          "characterColor": "#1E9E5A",
          "trackColor": "#FFE14A",
          "trackBackground": "#0C2B21",
          "pattern": "grid",
          "patternSpacing": 10,
          "patternOpacity": 0.075,
          "font": "bricolage-grotesque.woff2",
          "fontWeight": 800,
          "motion": "palco"
        }
        """,
        "palco-night": """
        {
          "name": "Palco Night",
          "description": "Palco after dark: ink paper, light lines, the same marker and mascot.",
          "background": "#0C2B21",
          "textColor": "#F6F8F1",
          "iconColor": "#F6F8F1",
          "accentColor": "#FFE14A",
          "stampColor": "#FF7A2F",
          "characterColor": "#3CCB7F",
          "trackColor": "#FFE14A",
          "trackBackground": "#F6F8F1",
          "pattern": "grid",
          "patternSpacing": 10,
          "patternOpacity": 0.06,
          "font": "bricolage-grotesque.woff2",
          "fontWeight": 800,
          "motion": "palco"
        }
        """,
        "neon": """
        {
          "name": "Neon",
          "description": "Black bar, hot pink outlines and jelly motion.",
          "background": "#07070A",
          "textColor": "#FF4FD8",
          "iconColor": "#FF4FD8",
          "borderColor": "#FF4FD8",
          "borderWidth": 1.4,
          "cornerRadius": 15,
          "accentColor": "#00F0FF",
          "trackColor": "#00F0FF",
          "trackBackground": "#2A0F2A",
          "pattern": "lines",
          "patternOpacity": 0.08,
          "patternSpacing": 6,
          "motion": "elastica"
        }
        """,
        "paper": """
        {
          "name": "Paper",
          "description": "Plain light paper with dark ink and the Palco highlight; the mascot only rides the sliders unless you add the palco item.",
          "background": "#FAF7F0",
          "textColor": "#1F1B16",
          "iconColor": "#1F1B16",
          "accentColor": "#B8E986",
          "stampColor": "#F5A623",
          "trackColor": "#B8E986",
          "trackBackground": "#1F1B16",
          "pattern": "grid",
          "patternSpacing": 12,
          "patternOpacity": 0.06,
          "motion": "palco"
        }
        """,
    ]

    // MARK: Schema and read-me

    static let schema = """
    {
      "$schema": "http://json-schema.org/draft-07/schema#",
      "title": "Touch Bar theme",
      "description": "A theme file. Every key is optional; keys on the preset's theme item win over the file.",
      "type": "object",
      "additionalProperties": false,
      "definitions": {
        "color": { "type": "string", "pattern": "^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$", "description": "#RRGGBB or #RRGGBBAA" }
      },
      "properties": {
        "$schema": { "type": "string" },
        "name": { "type": "string", "description": "Shown in the status menu." },
        "description": { "type": "string" },
        "author": { "type": "string" },
        "background": { "$ref": "#/definitions/color", "description": "The bar itself, also inside open groups." },
        "buttonBackground": { "$ref": "#/definitions/color", "description": "Buttons that draw a background (borderless widgets stay borderless)." },
        "textColor": { "$ref": "#/definitions/color" },
        "iconColor": { "$ref": "#/definitions/color", "description": "Template icons: SF Symbols and bundled icons." },
        "borderColor": { "$ref": "#/definitions/color", "description": "Outline of every button." },
        "borderWidth": { "type": "number", "minimum": 0, "maximum": 6 },
        "cornerRadius": { "type": "number", "minimum": 0, "maximum": 15 },
        "accentColor": { "$ref": "#/definitions/color", "description": "The highlight under the finger (palco) and the default slider value colour." },
        "stampColor": { "$ref": "#/definitions/color", "description": "Palco: buttons with their own background become stamps of this colour." },
        "characterColor": { "$ref": "#/definitions/color", "description": "Palco: the mascot's body." },
        "trackColor": { "$ref": "#/definitions/color", "description": "Sliders: the value part." },
        "trackBackground": { "$ref": "#/definitions/color", "description": "Sliders: the rest." },
        "pattern": { "enum": ["none", "grid", "dots", "lines"], "description": "Drawn behind the buttons." },
        "patternColor": { "$ref": "#/definitions/color", "description": "Defaults to textColor." },
        "patternOpacity": { "type": "number", "minimum": 0, "maximum": 1 },
        "patternSpacing": { "type": "number", "minimum": 4, "maximum": 30 },
        "font": { "type": "string", "description": "A font family name (\\"Avenir Next\\") or a font file: absolute, ~/..., relative to the support folder, in fonts/, or bundled." },
        "fontWeight": { "type": "number", "minimum": 100, "maximum": 900 },
        "motion": { "enum": ["standard", "elastica", "palco"], "description": "standard: the system's. elastica: jelly press, ripple, drop-in groups. palco: elastica on paper, marker highlight, stamps, mascot." }
      }
    }
    """

    static let readMe = """
    # Themes

    A theme is a JSON file in this folder. To make one:

    1. Copy a file from `examples/` to this folder and rename it, e.g. `mine.json`.
    2. Change the colours. Your editor autocompletes the keys (the file points at `theme.schema.json`).
    3. Pick it in the status menu (Theme > mine), or put `{"type": "theme", "use": "mine"}` in your preset.

    Saving the file updates the Touch Bar right away. Files in `examples/` are rewritten on every launch:
    edit copies, not the originals.

    Fonts: put .ttf, .otf or .woff2 files in `../fonts/` and use the file name in `"font"`.
    """
}

extension Theme {
    /// Fills in the keys a theme file has (colours as #RRGGBB, numbers, strings); keys already set stay.
    mutating func fill(from dict: [String: Any]) {
        func color(_ key: String) -> NSColor? { (dict[key] as? String)?.hexColor }
        func number(_ key: String) -> CGFloat? { (dict[key] as? NSNumber).map { CGFloat(truncating: $0) } }
        func text(_ key: String) -> String? { dict[key] as? String }
        barBackground = barBackground ?? color("background")
        buttonBackground = buttonBackground ?? color("buttonBackground")
        textColor = textColor ?? color("textColor")
        iconColor = iconColor ?? color("iconColor")
        borderColor = borderColor ?? color("borderColor")
        borderWidth = borderWidth ?? number("borderWidth")
        cornerRadius = cornerRadius ?? number("cornerRadius")
        trackColor = trackColor ?? color("trackColor")
        trackBackground = trackBackground ?? color("trackBackground")
        accentColor = accentColor ?? color("accentColor")
        stampColor = stampColor ?? color("stampColor")
        characterColor = characterColor ?? color("characterColor")
        pattern = pattern ?? text("pattern")
        patternColor = patternColor ?? color("patternColor")
        patternOpacity = patternOpacity ?? number("patternOpacity")
        patternSpacing = patternSpacing ?? number("patternSpacing")
        font = font ?? text("font")
        fontWeight = fontWeight ?? number("fontWeight")
        motion = motion ?? text("motion")
    }
}

// MARK: - Fonts

enum ThemeFont {
    private static var cache: [String: CTFontDescriptor] = [:]

    /// The theme's font at a size: a variable font gets its weight (wght) and optical size (opsz) set, a family
    /// name gets the nearest weight. Nil when the theme names no font or it cannot be found.
    static func font(_ reference: String?, size: CGFloat, weight: CGFloat?) -> NSFont? {
        guard let reference = reference, !reference.isEmpty else { return nil }
        let wanted = weight ?? 700
        if let base = descriptor(for: reference) {
            let axes: [NSNumber: NSNumber] = [
                NSNumber(value: 0x7767_6874): NSNumber(value: Double(wanted)), // wght
                NSNumber(value: 0x6F70_737A): NSNumber(value: Double(min(96, max(12, size)))), // opsz
            ]
            let varied = CTFontDescriptorCreateCopyWithAttributes(base, [kCTFontVariationAttribute as String: axes] as CFDictionary)
            return CTFontCreateWithFontDescriptor(varied, size, nil) as NSFont
        }
        let manager = NSFontManager.shared
        let appKitWeight = max(1, min(14, Int((wanted / 900 * 14).rounded())))
        return manager.font(withFamily: reference, traits: [], weight: appKitWeight, size: size) ?? NSFont(name: reference, size: size)
    }

    private static func descriptor(for reference: String) -> CTFontDescriptor? {
        let fileTypes = ["ttf", "otf", "woff2", "woff", "ttc"]
        guard fileTypes.contains((reference as NSString).pathExtension.lowercased()) else { return nil }
        if let cached = cache[reference] { return cached }
        let expanded = NSString(string: reference).expandingTildeInPath
        var candidates = [URL]()
        if expanded.hasPrefix("/") {
            candidates.append(URL(fileURLWithPath: expanded))
        } else {
            let support = URL(fileURLWithPath: appSupportDirectory)
            candidates.append(support.appendingPathComponent(reference))
            candidates.append(support.appendingPathComponent("fonts").appendingPathComponent(reference))
            candidates.append(support.appendingPathComponent("fontes").appendingPathComponent(reference))
            if let bundled = Bundle.main.resourceURL?.appendingPathComponent("Fonts").appendingPathComponent(reference) {
                candidates.append(bundled)
            }
        }
        for url in candidates where FileManager.default.fileExists(atPath: url.path) {
            if let list = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor], let first = list.last {
                cache[reference] = first
                return first
            }
        }
        return nil
    }
}

// MARK: - Watching theme files

/// Reloads the bar when a theme file changes: the themes folder (new files, editors that save by renaming)
/// and the file of the theme in use (editors that write in place).
final class ThemeWatcher {
    static let shared = ThemeWatcher()
    private var sources: [DispatchSourceFileSystemObject] = []
    private var watchedFile: URL?

    func watch(file: URL?) {
        guard sources.isEmpty || file != watchedFile else { return }
        sources.forEach { $0.cancel() }
        sources = []
        watchedFile = file
        try? FileManager.default.createDirectory(at: ThemeLibrary.folder, withIntermediateDirectories: true)
        add(ThemeLibrary.folder)
        if let file = file { add(file) }
    }

    private func add(_ url: URL) {
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .delete, .rename, .extend], queue: .main)
        source.setEventHandler { [weak self] in
            TouchBarController.shared.scheduleReload(path: standardConfigPath)
            // A file replaced by an atomic save is a new file: watch it again.
            if let file = self?.watchedFile, url == file, source.data.contains(.delete) || source.data.contains(.rename) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self?.sources.forEach { $0.cancel() }
                    self?.sources = []
                    self?.watch(file: file)
                }
            }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        sources.append(source)
    }
}

// MARK: - Theme menu

extension NSColor {
    /// #RRGGBB, or #RRGGBBAA when it is not opaque.
    var hexString: String {
        guard let c = usingColorSpace(.sRGB) else { return "#000000" }
        let r = Int((c.redComponent * 255).rounded()), g = Int((c.greenComponent * 255).rounded()), b = Int((c.blueComponent * 255).rounded())
        let a = Int((c.alphaComponent * 255).rounded())
        return a < 255 ? String(format: "#%02X%02X%02X%02X", r, g, b, a) : String(format: "#%02X%02X%02X", r, g, b)
    }
}

extension Theme {
    /// The theme as a theme file, to start a new one from what is on the bar.
    func fileContents(name: String) -> String {
        var dict: [String: Any] = ["name": name]
        let colors: [(String, NSColor?)] = [
            ("background", barBackground), ("buttonBackground", buttonBackground), ("textColor", textColor),
            ("iconColor", iconColor), ("borderColor", borderColor), ("trackColor", trackColor),
            ("trackBackground", trackBackground), ("accentColor", accentColor), ("stampColor", stampColor),
            ("characterColor", characterColor), ("patternColor", patternColor),
        ]
        for (key, color) in colors { if let color = color { dict[key] = color.hexString } }
        let numbers: [(String, CGFloat?)] = [("borderWidth", borderWidth), ("cornerRadius", cornerRadius),
                                             ("patternOpacity", patternOpacity), ("patternSpacing", patternSpacing),
                                             ("fontWeight", fontWeight)]
        for (key, value) in numbers { if let value = value { dict[key] = Double(value) } }
        for (key, value) in [("pattern", pattern), ("font", font), ("motion", motion)] { if let value = value { dict[key] = value } }
        dict["$schema"] = "./theme.schema.json"
        let data = (try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }
}

extension AppDelegate {
    func themeMenuItem() -> NSMenuItem {
        let submenu = NSMenu()
        let fromPreset = NSMenuItem(title: NSLocalizedString("From Preset", bundle: L10n.bundle, comment: "Theme menu: use the preset's own theme"), action: #selector(pickTheme(_:)), keyEquivalent: "")
        fromPreset.target = self
        fromPreset.state = ThemeLibrary.override == nil ? .on : .off
        submenu.addItem(fromPreset)
        submenu.addItem(NSMenuItem.separator())
        var addedUserSeparator = false
        for entry in ThemeLibrary.all {
            if !entry.isFactory, !addedUserSeparator {
                submenu.addItem(NSMenuItem.separator())
                addedUserSeparator = true
            }
            let item = NSMenuItem(title: entry.title, action: #selector(pickTheme(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = entry.name
            item.state = ThemeLibrary.override == entry.name ? .on : .off
            submenu.addItem(item)
        }
        submenu.addItem(NSMenuItem.separator())
        let newTheme = NSMenuItem(title: NSLocalizedString("New Theme from Current…", bundle: L10n.bundle, comment: "Theme menu"), action: #selector(newThemeFromCurrent(_:)), keyEquivalent: "")
        newTheme.target = self
        submenu.addItem(newTheme)
        let openFolder = NSMenuItem(title: NSLocalizedString("Open Themes Folder", bundle: L10n.bundle, comment: "Theme menu"), action: #selector(openThemesFolder(_:)), keyEquivalent: "")
        openFolder.target = self
        submenu.addItem(openFolder)
        let item = NSMenuItem(title: NSLocalizedString("Theme", bundle: L10n.bundle, comment: "Status menu: theme submenu"), action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }

    @objc func pickTheme(_ item: NSMenuItem) {
        ThemeLibrary.override = item.representedObject as? String
        TouchBarController.shared.scheduleReload(path: standardConfigPath)
        createMenu()
    }

    /// Saves what is on the bar as themes/my-theme.json (my-theme-2, -3...), picks it and opens it to edit.
    @objc func newThemeFromCurrent(_: Any?) {
        ThemeLibrary.installExamples()
        var name = "my-theme"
        var counter = 1
        while FileManager.default.fileExists(atPath: ThemeLibrary.folder.appendingPathComponent(name + ".json").path) {
            counter += 1
            name = "my-theme-\(counter)"
        }
        let url = ThemeLibrary.folder.appendingPathComponent(name + ".json")
        let title = counter == 1 ? "My Theme" : "My Theme \(counter)"
        try? TouchBarController.shared.theme.fileContents(name: title).write(to: url, atomically: true, encoding: .utf8)
        ThemeLibrary.override = name
        TouchBarController.shared.scheduleReload(path: standardConfigPath)
        createMenu()
        NSWorkspace.shared.open(url)
    }

    @objc func openThemesFolder(_: Any?) {
        ThemeLibrary.installExamples()
        NSWorkspace.shared.open(ThemeLibrary.folder)
    }
}
