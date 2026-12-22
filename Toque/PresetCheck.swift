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
        case let .object(object):
            let isCharacter = !Set(object.keys).isDisjoint(with: ["parts", "pivots", "colors"])
            return Result(problems: isCharacter ? characterProblems(object) : themeProblems(object),
                          summary: isCharacter ? "a character" : "a theme")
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
        if type == "theme" {
            // Colours and all: a theme item takes the keys of a theme file, and a few of any item's.
            let ofAnyItem = ["type", "use", "align", "width", "bordered", "title", "matchAppId"]
            problems += themeProblems(JSONObject(item.entries.filter { !ofAnyItem.contains($0.key) }))
        } else {
            problems += colourProblems(item)
        }
        problems += imageProblems(item)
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
            item[key].flatMap { colourProblem($0, key: key) }
        }
    }

    /// Stricter than the bar, which reads any six letters as a colour: "yellow" is black there.
    private static func colourProblem(_ value: JSONValue, key: String) -> String? {
        if case .null = value { return nil }
        guard let text = value.stringValue else { return "\"\(key)\" is a colour between quotes, like \"#FF8800\"" }
        return text.strictHexColor == nil ? "\"\(key)\" is not a colour like #FF8800: \(text)" : nil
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

// MARK: - Theme files

extension PresetCheck {
    /// The schema that editors use (themes/theme.schema.json), so a key it gains is known here too.
    private static let schema = (try? JSONSerialization.jsonObject(with: Data(ThemeLibrary.schema.utf8))) as? [String: Any] ?? [:]

    static func themeProblems(_ theme: JSONObject) -> [String] {
        var problems = objectProblems(theme, rules: schema, inside: "")
        if let font = theme["font"]?.stringValue, !font.isEmpty, ThemeFont.font(font, size: 14, weight: 400) == nil {
            problems.append("this Mac has no font \"\(font)\", and there is no such file")
        }
        return problems
    }

    private static func objectProblems(_ object: JSONObject, rules: [String: Any], inside parent: String) -> [String] {
        let known = rules["properties"] as? [String: Any] ?? [:]
        return object.entries.flatMap { entry -> [String] in
            guard let rule = known[entry.key] as? [String: Any] else {
                return isNote(entry.key) ? [] : [unknownKey(entry.key, among: known.keys.sorted(), inside: parent)]
            }
            return valueProblems(entry.value, rule: rule, key: parent + entry.key)
        }
    }

    private static func valueProblems(_ value: JSONValue, rule: [String: Any], key: String) -> [String] {
        if case .null = value { return [] }
        if let reference = rule["$ref"] as? String {
            let name = reference.split(separator: "/").last.map(String.init) ?? ""
            if name == "color" { return colourProblem(value, key: key).map { [$0] } ?? [] }
            let definitions = schema["definitions"] as? [String: Any]
            return valueProblems(value, rule: definitions?[name] as? [String: Any] ?? [:], key: key)
        }
        if let forms = rule["oneOf"] as? [[String: Any]] {
            // "effect" is a name or an object: the form that looks like the value is the one that was meant.
            let isObject = value.objectValue != nil
            return forms.first { ($0["type"] as? String == "object") == isObject }.map { valueProblems(value, rule: $0, key: key) } ?? []
        }
        if let names = rule["enum"] as? [String] {
            if let text = value.stringValue, names.contains(text) { return [] }
            let given = value.stringValue.map { ", not \"\($0)\"" + suggestion(for: $0, in: names) } ?? ""
            return ["\"\(key)\" is one of \(names.joined(separator: ", "))\(given)"]
        }
        switch rule["type"] as? String {
        case "number":
            guard let number = value.doubleValue else { return ["\"\(key)\" is a number, without quotes"] }
            let low = (rule["minimum"] as? NSNumber)?.doubleValue ?? -.infinity
            let high = (rule["maximum"] as? NSNumber)?.doubleValue ?? .infinity
            return low ... high ~= number ? [] : [String(format: "\"%@\" goes from %g to %g, not %g", key, low, high, number)]
        case "array":
            guard let list = value.arrayValue, !list.isEmpty else { return ["\"\(key)\" is a list between [ and ]"] }
            let each = rule["items"] as? [String: Any] ?? [:]
            return list.flatMap { valueProblems($0, rule: each, key: key) }
        case "object":
            return value.objectValue.map { objectProblems($0, rules: rule, inside: key + ".") } ?? []
        case "string":
            return value.stringValue == nil ? ["\"\(key)\" is a text between quotes"] : []
        default:
            return []
        }
    }

    private static func unknownKey(_ key: String, among known: [String], inside parent: String) -> String {
        "there is no key \"\(parent)\(key)\"\(suggestion(for: key, in: known))"
    }

    /// A remark left in the file on purpose: "_note", "//", "comment", "$schema".
    private static func isNote(_ key: String) -> Bool {
        key.hasPrefix("_") || key.hasPrefix("/") || key.hasPrefix("$") || key.lowercased().hasPrefix("comment")
    }
}

// MARK: - Characters

extension PresetCheck {
    private static let parts = ["body", "bodyShadow", "detail", "eye", "eyeClosed", "eyeStar", "mouth", "mouthOpen",
                                "backLeg", "frontLeg", "backShoe", "frontShoe", "arm", "tail", "sound",
                                "prop", "propShadow", "propMouth"]
    private static let pivots = ["whole", "frontLeg", "backLeg", "arm", "prop", "eye", "mouthOpen", "sound"]
    private static let characterColours = ["outline", "face", "body", "shoes", "eyeStar", "sound"]

    static func characterProblems(_ character: JSONObject) -> [String] {
        guard let drawn = character["parts"]?.objectValue else { return ["a character has its drawing in \"parts\": { … }"] }
        var problems = drawn.entries.flatMap { part -> [String] in
            guard parts.contains(part.key) else {
                return isNote(part.key) ? [] : [unknownKey(part.key, among: parts, inside: "parts.")]
            }
            return shapeProblems(part.value, key: "parts." + part.key)
        }
        for pivot in character["pivots"]?.objectValue?.entries ?? [] where !isNote(pivot.key) {
            if !pivots.contains(pivot.key) {
                problems.append(unknownKey(pivot.key, among: pivots, inside: "pivots."))
            } else if pivot.value.arrayValue?.compactMap(\.doubleValue).count != 2 {
                problems.append("\"pivots.\(pivot.key)\" is a point, like [100, 190]")
            }
        }
        for colour in character["colors"]?.objectValue?.entries ?? [] where !isNote(colour.key) {
            if !characterColours.contains(colour.key) {
                problems.append(unknownKey(colour.key, among: characterColours, inside: "colors."))
            } else {
                problems += (colour.value.arrayValue ?? [colour.value]).compactMap { colourProblem($0, key: "colors." + colour.key) }
            }
        }
        return problems
    }

    private static func shapeProblems(_ value: JSONValue, key: String) -> [String] {
        if let path = value.stringValue {
            // Anything else, an arc (A) or a T, is skipped by the bar and leaves the drawing broken.
            let others = Set(path.filter { $0.isLetter && !"MLHVCSQZE".contains($0.uppercased()) }).map(String.init).sorted()
            if !others.isEmpty {
                return ["\"\(key)\" uses \(others.joined(separator: ", ")); a path is drawn with M L H V C S Q Z only"]
            }
            return SVGPath.path(path).isEmpty ? ["\"\(key)\" draws nothing"] : []
        }
        if let list = value.arrayValue { return list.flatMap { shapeProblems($0, key: key) } }
        let ellipse = value.objectValue?["ellipse"]?.arrayValue?.compactMap(\.doubleValue).count
        let rect = value.objectValue?["rect"]?.arrayValue?.compactMap(\.doubleValue).count
        if ellipse == 4 || rect == 4 || rect == 5 { return [] }
        return ["\"\(key)\" is a path between quotes, {\"ellipse\": [x, y, w, h]} or {\"rect\": [x, y, w, h, radius]}"]
    }
}
