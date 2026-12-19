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

    /// While a text field of another app has the focus, Toque steps aside so its typing suggestions show.
    @UserDefault(key: "io.github.jotage0410.toque.settings.stepAsideWhileTyping", defaultValue: true)
    static var stepAsideWhileTyping: Bool
    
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
