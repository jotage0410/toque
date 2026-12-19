// A drawn Touch Bar for previews outside the customizer (the welcome window): the items of a preset in their
// zones, in a theme's colours and paper. It is a sketch, not the live preview: widgets show sample values and
// nothing runs, so it can show a preset before it is applied.

import AppKit
import SwiftUI

struct BarSketchTheme {
    var background = Color.black
    var button = Color(white: 0.23)
    var text = Color.white
    var icon = Color.white
    var border: Color?
    var borderWidth: CGFloat = 0
    var cornerRadius: CGFloat = 7
    var track = Color.white
    var trackBackground = Color(white: 0.32)
    var accent = Color(red: 0.04, green: 0.52, blue: 1)
    var pattern = "none"
    var patternColor: Color?
    var patternOpacity: Double = 0.075
    var patternSpacing: CGFloat = 10
    /// Palco: the colour of buttons that have their own background.
    var stamp: Color?

    init() {}

    /// The keys of a theme file (or of a preset's theme item); anything missing keeps the system look.
    init(_ dict: [String: Any]) {
        func color(_ key: String) -> Color? { (dict[key] as? String).flatMap(HexColor.color(from:)) }
        func number(_ key: String) -> CGFloat? { (dict[key] as? NSNumber).map { CGFloat(truncating: $0) } }
        background = color("background") ?? background
        button = color("buttonBackground") ?? button
        text = color("textColor") ?? text
        icon = color("iconColor") ?? color("textColor") ?? icon
        border = color("borderColor")
        borderWidth = number("borderWidth") ?? (border == nil ? 0 : 1)
        cornerRadius = number("cornerRadius") ?? cornerRadius
        accent = color("accentColor") ?? accent
        track = color("trackColor") ?? accent
        trackBackground = color("trackBackground") ?? trackBackground
        let motion = dict["motion"] as? String
        pattern = dict["pattern"] as? String ?? (motion == "palco" ? "grid" : "none")
        patternColor = color("patternColor")
        patternOpacity = Double(number("patternOpacity") ?? 0.075)
        patternSpacing = max(4, number("patternSpacing") ?? 10)
        // Palco draws buttons on the paper and turns those with their own background into stamps.
        if motion == "palco" {
            button = .clear
            stamp = color("stampColor")
        }
    }

    /// A theme by name (factory or the user's), nil when there is no such theme.
    static func named(_ name: String) -> BarSketchTheme? { ThemeLibrary.load(name).map { BarSketchTheme($0) } }

    /// The look a preset gets: `override` (a theme name) when given, else its theme item (the file it uses with
    /// the item's own keys on top), else the system look.
    static func resolve(items: [PresetItem], override: String?) -> BarSketchTheme {
        if let override = override, let theme = named(override) { return theme }
        guard let item = items.first(where: { $0.type == "theme" }) else { return BarSketchTheme() }
        var dict = item.json["use"]?.stringValue.flatMap(ThemeLibrary.load) ?? [:]
        for entry in item.json.entries where entry.key != "type" && entry.key != "use" {
            switch entry.value {
            case let .string(value): dict[entry.key] = value
            case let .int(value): dict[entry.key] = NSNumber(value: value)
            case let .double(value): dict[entry.key] = NSNumber(value: value)
            default: break
            }
        }
        return BarSketchTheme(dict)
    }
}

enum BarSketch {
    /// Top-level items of a preset file, without parsing errors getting in the way (a broken file draws nothing).
    static func items(from data: Data?) -> [PresetItem] {
        guard let data = data, let text = String(data: data, encoding: .utf8),
              case let .array(elements)? = try? JSONValue.parse(text) else { return [] }
        return elements.compactMap { $0.objectValue.map { PresetItem(json: $0) } }
    }

    static let height: CGFloat = 30
    static let spacing: CGFloat = 6

    /// Width on the Touch Bar in points: the preset's own, else a typical width for the widget.
    static func width(of item: PresetItem) -> CGFloat {
        if let width = item.json["width"]?.doubleValue, width > 0 { return CGFloat(width) }
        switch item.type {
        case "timeButton", "cpu": return 54
        case "battery": return 80
        case "weather", "yandexWeather": return 66
        case "music": return 170
        case "volume", "brightness", "keyboardBrightness": return 130
        case "claudeCode": return 150
        case "escape": return 64
        default:
            let hasImage = item.json["image"] != nil || IconLibrary.builtInDefaults[item.type] != nil
            if let title = item.configuredTitle { return CGFloat(title.count) * 7.5 + (hasImage ? 40 : 24) }
            return 44
        }
    }

    static func visibleItems(_ items: [PresetItem]) -> [PresetItem] {
        items.filter { $0.type != "theme" && !$0.isGesture }
    }
}

struct BarSketchView: View {
    let items: [PresetItem]
    let theme: BarSketchTheme
    /// Largest scale; the sketch shrinks to fit the width it is given.
    var maxScale: CGFloat = 1.35

    private var visible: [PresetItem] { BarSketch.visibleItems(items) }

    private var naturalWidth: CGFloat {
        let widths = visible.map(BarSketch.width(of:)).reduce(0, +)
        return widths + CGFloat(max(visible.count - 1, 0)) * BarSketch.spacing + 24
    }

    var body: some View {
        GeometryReader { proxy in
            let scale = min(maxScale, max(0.45, (proxy.size.width - 8) / max(naturalWidth, 200)))
            bar(scale: scale)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Touch Bar preview")
    }

    private func bar(scale s: CGFloat) -> some View {
        let barHeight = (BarSketch.height + 8) * s
        return ZStack {
            RoundedRectangle(cornerRadius: 7 * s, style: .continuous).fill(theme.background)
            BarPaper(theme: theme, scale: s)
                .clipShape(RoundedRectangle(cornerRadius: 7 * s, style: .continuous))
            HStack(spacing: BarSketch.spacing * s) {
                zone(.left, scale: s)
                Spacer(minLength: BarSketch.spacing * s)
                zone(.center, scale: s)
                Spacer(minLength: BarSketch.spacing * s)
                zone(.right, scale: s)
            }
            .padding(.horizontal, 6 * s)
        }
        .frame(height: barHeight)
        .padding(3 * s)
        .background(
            RoundedRectangle(cornerRadius: 10 * s, style: .continuous)
                .fill(Color.black)
                .overlay(RoundedRectangle(cornerRadius: 10 * s, style: .continuous).stroke(Color.white.opacity(0.09), lineWidth: 1))
        )
        .shadow(color: Color.black.opacity(0.18), radius: 10 * s, y: 4 * s)
    }

    private func zone(_ align: PresetAlign, scale: CGFloat) -> some View {
        HStack(spacing: BarSketch.spacing * scale) {
            ForEach(visible.filter { $0.align == align }) { item in
                SketchChip(item: item, theme: theme, scale: scale)
            }
        }
    }
}

/// The theme's paper (grid, dots or lines), drawn like Theme.addPattern on the real bar.
private struct BarPaper: View {
    let theme: BarSketchTheme
    let scale: CGFloat

    var body: some View {
        Canvas { context, size in
            guard theme.pattern != "none" else { return }
            let step = theme.patternSpacing * scale
            let line = max(0.5, scale)
            var path = Path()
            var rows: [CGFloat] = []
            var y = 4 * scale
            while y < size.height { rows.append(y); y += step }
            switch theme.pattern {
            case "dots":
                var x = step / 2
                while x < size.width {
                    for row in rows { path.addEllipse(in: CGRect(x: x - 0.75 * scale, y: row - 0.75 * scale, width: 1.5 * scale, height: 1.5 * scale)) }
                    x += step
                }
            case "lines":
                for row in rows { path.addRect(CGRect(x: 0, y: row, width: size.width, height: line)) }
            default:
                var x: CGFloat = 0
                while x < size.width { path.addRect(CGRect(x: x, y: 0, width: line, height: size.height)); x += step }
                for row in rows { path.addRect(CGRect(x: 0, y: row, width: size.width, height: line)) }
            }
            context.fill(path, with: .color((theme.patternColor ?? theme.text).opacity(theme.patternOpacity)))
        }
        .allowsHitTesting(false)
    }
}

private struct SketchChip: View {
    let item: PresetItem
    let theme: BarSketchTheme
    let scale: CGFloat

    private var bordered: Bool { PresetItem.showsBorder(in: item.json) }
    private var fill: Color {
        guard let own = item.json["background"]?.stringValue.flatMap(HexColor.color(from:)) else { return theme.button }
        return theme.stamp ?? own
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(theme.cornerRadius, 15) * scale, style: .continuous)
        content
            .font(.system(size: 12.5 * scale, weight: .medium))
            .foregroundColor(theme.text)
            .lineLimit(1)
            .padding(.horizontal, 6 * scale)
            .frame(width: BarSketch.width(of: item) * scale, height: BarSketch.height * scale)
            .background(bordered ? shape.fill(fill) : nil)
            .overlay(bordered && theme.borderWidth > 0 ? shape.strokeBorder(theme.border ?? .clear, lineWidth: theme.borderWidth * scale) : nil)
    }

    @ViewBuilder private var content: some View {
        switch item.type {
        case "escape":
            Text(verbatim: "esc")
        case "timeButton":
            Text(verbatim: "14:00").monospacedDigit()
        case "battery":
            label(symbol: "battery.75", text: "86%")
        case "cpu":
            label(text: "12%")
        case "weather", "yandexWeather":
            label(symbol: "cloud.sun", text: "22°")
        case "claudeCode":
            label(symbol: "sparkle", text: "Claude")
        case "music":
            label(symbol: "music.note", text: L10n.tr("Now Playing"))
        case "channel":
            HStack(spacing: 5 * scale) {
                Circle().fill(theme.accent).frame(width: 5 * scale, height: 5 * scale)
                Text(verbatim: item.configuredTitle ?? item.json["id"]?.stringValue ?? "")
            }
        case "volume", "brightness", "keyboardBrightness":
            slider(symbol: item.type == "volume" ? "speaker.wave.2.fill" : item.type == "brightness" ? "sun.max.fill" : "light.max")
        default:
            label(text: item.configuredTitle)
        }
    }

    /// The item's own image (embedded, bundled icon or SF Symbol) or the type's default icon, then a text.
    private func label(symbol: String? = nil, text: String?) -> some View {
        HStack(spacing: 5 * scale) {
            icon(fallback: symbol)
            if let text = text, !text.isEmpty { Text(verbatim: text) }
        }
    }

    @ViewBuilder private func icon(fallback: String?) -> some View {
        let size = 15 * scale
        if let systemName = item.json["image"]?.objectValue?["systemName"]?.stringValue {
            Image(systemName: systemName).font(.system(size: 13 * scale, weight: .medium)).foregroundColor(theme.icon)
        } else if let image = item.previewImage {
            if image.isTemplate {
                Image(nsImage: image).renderingMode(.template).resizable().scaledToFit()
                    .frame(width: size, height: size).foregroundColor(theme.icon)
            } else {
                Image(nsImage: image).resizable().scaledToFit().frame(width: size, height: size)
            }
        } else if let fallback = fallback {
            Image(systemName: fallback).font(.system(size: 13 * scale, weight: .medium)).foregroundColor(theme.icon)
        } else if item.configuredTitle == nil, let info = item.typeInfo {
            Image(systemName: info.symbolName).font(.system(size: 13 * scale, weight: .medium)).foregroundColor(theme.icon)
        } else if item.configuredTitle == nil {
            // A widget the sketch does not know (the mascot, Codex usage...): a quiet placeholder, not a "?".
            Capsule().fill(theme.text.opacity(0.16)).frame(width: 22 * scale, height: 5 * scale)
        }
    }

    private func slider(symbol: String) -> some View {
        HStack(spacing: 6 * scale) {
            Image(systemName: symbol).font(.system(size: 11 * scale, weight: .semibold)).foregroundColor(theme.icon)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.trackBackground)
                    Capsule().fill(theme.track).frame(width: proxy.size.width * 0.62)
                }
                .frame(height: 4 * scale)
                .frame(maxHeight: .infinity)
            }
        }
    }
}
