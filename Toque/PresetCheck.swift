// `Toque --check [file]`, what `toque check` runs: every mistake of a preset at once, without opening the app.
//
// The bar itself is forgiving: an unknown type becomes a button that says "unknown", and a theme, an icon or a
// colour that does not exist is left out without a word. That is right for a bar in use and wrong for whoever is
// writing one, a person or Claude, so this says all of it. English only, like the rest of the command.

import AppKit

enum PresetCheck {
    /// The command line's answer, or nil when the app should open as usual.
    static func run(_ arguments: [String]) -> Int32? {
        guard arguments.count > 1, arguments[1] == "--check" else { return nil }
        if let path = Bundle.main.path(forResource: "en", ofType: "lproj"), let english = Bundle(path: path) {
            L10n.bundle = english
        }
        let path = NSString(string: arguments.count > 2 ? arguments[2] : appSupportDirectory + "/items.json").expandingTildeInPath
        let name = (path as NSString).lastPathComponent
        guard let data = FileManager.default.contents(atPath: path) else {
            print("\(name): there is no such file, or it cannot be read (\(path))")
            return 1
        }
        let result = check(data)
        result.problems.forEach { print("\(name): \($0)") }
        if result.problems.isEmpty { print("\(name): no problems (\(result.summary))") }
        return result.problems.isEmpty ? 0 : 1
    }

    struct Result {
        var problems: [String] = []
        var summary = ""
    }

    static func check(_ data: Data, themeExists: (String) -> Bool = { ThemeLibrary.load($0) != nil }) -> Result {
        let root: JSONValue
        do {
            guard let text = String(data: data, encoding: .utf8) else { return Result(problems: ["the file is not UTF-8 text"]) }
            root = try JSONValue.parse(text)
        } catch {
            return Result(problems: [error.localizedDescription])
        }
        switch root {
        case let .array(items):
            let problems = items.enumerated().flatMap { check($1, at: "item \($0 + 1)", themeExists: themeExists) }
            return Result(problems: problems, summary: items.count == 1 ? "1 item" : "\(items.count) items")
        case .object:
            // A theme or a character. Their keys are not checked here.
            return Result(summary: "valid JSON; only the items of a bar are checked in detail")
        default:
            return Result(problems: ["a bar is a list of items between [ and ]"])
        }
    }

    private static func check(_ value: JSONValue, at position: String, themeExists: (String) -> Bool) -> [String] {
        guard case let .object(item) = value else { return ["\(position) is not an object between { and }"] }
        guard let type = item["type"]?.stringValue else { return ["\(position) has no \"type\""] }
        let place = "\(position) (\(type))"
        guard SupportedTypesHolder.allNames.contains(type) else {
            return ["\(place): there is no such type\(suggestion(for: type, in: SupportedTypesHolder.allNames))"]
        }
        var problems: [String] = []
        var children: [JSONValue] = []
        var own = item
        if type == "group", case let .array(items)? = item["items"] {
            // Each one is checked by itself below, so that one mistake is not told twice.
            children = items
            own["items"] = .array([])
        }
        problems += actionProblems(item)
        // An action that does not exist would come up again here, in the decoder's words.
        if problems.isEmpty, let problem = decodingProblem(own, type: type) { problems.append(problem) }
        if type == "theme", let name = item["use"]?.stringValue, !themeExists(name) {
            problems.append("there is no theme \"\(name)\", built in or in themes/\(suggestion(for: name, in: ThemeLibrary.all.map(\.name)))")
        }
        problems += imageProblems(item) + colourProblems(item)
        if let pattern = item["matchAppId"]?.stringValue, (try? NSRegularExpression(pattern: pattern)) == nil {
            problems.append("\"matchAppId\" is not a valid regular expression: \(pattern)")
        }
        return problems.map { "\(place): \($0)" }
            + children.enumerated().flatMap { check($1, at: "\(position), button \($0 + 1)", themeExists: themeExists) }
    }

    /// The app's own decoders. `BarItemDefinition` turns the errors of a type or an action into "unknown", so
    /// those two are decoded once more by themselves.
    private static func decodingProblem(_ item: JSONObject, type: String) -> String? {
        let data = Data(JSONValue.object(item).serialized().utf8)
        let decoder = JSONDecoder()
        do {
            _ = try decoder.decode(BarItemDefinition.self, from: data)
            if ItemType.ItemTypeRaw(rawValue: type) != nil {
                _ = try decoder.decode(ItemType.self, from: data)
                _ = try decoder.decode(LegacyActionType.self, from: data)
                _ = try decoder.decode(LegacyLongActionType.self, from: data)
            }
            return nil
        } catch {
            return PresetDocument.describe(error)
        }
    }

    private static let actionNames = ["hidKey", "keyPress", "keyCombo", "appleScript", "shellScript", "openUrl", "shortcut"]

    private static func actionProblems(_ item: JSONObject) -> [String] {
        var names = [item["action"]?.stringValue, item["longAction"]?.stringValue]
        if case let .array(actions)? = item["actions"] { names += actions.map { $0.objectValue?["action"]?.stringValue } }
        return names.compactMap { $0 }.filter { !actionNames.contains($0) }
            .map { "there is no action \"\($0)\"\(suggestion(for: $0, in: actionNames))" }
    }

    private static func imageProblems(_ item: JSONObject) -> [String] {
        guard case let .object(image)? = item["image"] else { return [] }
        if let icon = image["icon"]?.stringValue {
            let names = IconLibrary.all.map(\.name)
            return names.contains(icon) ? [] : ["there is no icon \"\(icon)\"\(suggestion(for: icon, in: names))"]
        }
        if let symbol = image["systemName"]?.stringValue, NSImage(systemSymbolName: symbol, accessibilityDescription: nil) == nil {
            return ["this macOS has no SF Symbol \"\(symbol)\""]
        }
        if let file = image["filePath"]?.stringValue,
           !FileManager.default.fileExists(atPath: NSString(string: file).expandingTildeInPath) {
            return ["there is no image file \(file)"]
        }
        return []
    }

    private static let colourKeys = ["background", "textColor", "iconColor", "borderColor", "trackColor", "trackBackground",
                                     "buttonBackground", "accentColor", "stampColor", "characterColor", "patternColor"]

    private static func colourProblems(_ item: JSONObject) -> [String] {
        colourKeys.compactMap { key in
            guard let text = item[key]?.stringValue else { return nil }
            // `hexColor` reads any six letters, so "yellow" is black on the bar.
            let digits = text.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            guard text.hexColor == nil || !digits.allSatisfy(\.isHexDigit) else { return nil }
            return "\"\(key)\" is not a colour like #FF8800: \(text)"
        }
    }

    /// ". Did you mean "weather"?" when a name is one or two letters away.
    static func suggestion(for name: String, in names: [String]) -> String {
        let closest = names.map { ($0, distance(name.lowercased(), $0.lowercased())) }.min { $0.1 < $1.1 }
        guard let closest = closest, closest.1 <= 2, closest.1 < name.count else { return "" }
        return ". Did you mean \"\(closest.0)\"?"
    }

    /// How many letters to add, drop or change to go from one word to the other.
    private static func distance(_ first: String, _ second: String) -> Int {
        let target = Array(second)
        var row = Array(0...target.count)
        for (index, letter) in first.enumerated() {
            var diagonal = row[0]
            row[0] = index + 1
            for column in 0..<target.count {
                let changed = diagonal + (letter == target[column] ? 0 : 1)
                diagonal = row[column + 1]
                row[column + 1] = min(changed, diagonal + 1, row[column] + 1)
            }
        }
        return row[target.count]
    }
}
