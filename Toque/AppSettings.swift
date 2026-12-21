import Foundation

struct AppSettings {
    @UserDefault(key: "io.github.jotage0410.toque.settings.showControlStrip", defaultValue: false)
    static var showControlStripState: Bool
    
    @UserDefault(key: "io.github.jotage0410.toque.settings.hapticFeedback", defaultValue: true)
    static var hapticFeedbackState: Bool
    
    @UserDefault(key: "io.github.jotage0410.toque.settings.multitouchGestures", defaultValue: true)
    static var multitouchGestures: Bool
    
    /// Apps that keep their own Touch Bar: Toque steps aside while one of them is in front.
    @UserDefault(key: "io.github.jotage0410.toque.blackListedApps", defaultValue: [])
    static var blacklistedAppIds: [String]

    /// What happens while a text field of another app has the focus (TypingWatcher.swift). Before the typing
    /// bar this was a switch, "stepAsideWhileTyping": whoever turned it off keeps the bar as it is.
    static var whileTyping: TypingMode {
        get {
            let defaults = UserDefaults.standard
            if let raw = defaults.string(forKey: whileTypingKey), let mode = TypingMode(rawValue: raw) { return mode }
            return TypingMode.migrated(stepAsideWhileTyping: defaults.object(forKey: oldStepAsideKey) as? Bool)
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: whileTypingKey) }
    }
    private static let whileTypingKey = "io.github.jotage0410.toque.settings.whileTyping"
    private static let oldStepAsideKey = "io.github.jotage0410.toque.settings.stepAsideWhileTyping"

    /// Toque draws the bar of Chrome, Safari, Finder, Mail and Notes in the theme (AppBarItems.swift), instead of keeping its
    /// own middle there.
    @UserDefault(key: "io.github.jotage0410.toque.settings.appBars", defaultValue: true)
    static var appBars: Bool

    @UserDefault(key: "io.github.jotage0410.toque.dock.persistent", defaultValue: [])
    static var dockPersistentAppIds: [String]

    /// App language: follow the system (default), English, Simplified Chinese or Brazilian Portuguese. Stored under
    /// `L10n.languageDefaultsKey`; setting it also syncs `AppleLanguages` and refreshes the UI
    /// immediately (see Localization.swift).
    static var language: AppLanguage {
        get { L10n.language }
        set { L10n.setLanguage(newValue) }
    }
}

@propertyWrapper
struct UserDefault<T> {
    let key: String
    let defaultValue: T
    var wrappedValue: T {
        get {
            return UserDefaults.standard.object(forKey: key) as? T ?? defaultValue
        }
        set {
            UserDefaults.standard.set(newValue, forKey: key)
            UserDefaults.standard.synchronize()
        }
    }
}
