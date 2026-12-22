import Cocoa

class TimeTouchBarItem: CustomButtonTouchBarItem {
    private let dateFormatter = DateFormatter()
    private var timer: Timer?

    init(identifier: NSTouchBarItem.Identifier, formatTemplate: String, timeZone: String? = nil, locale: String? = nil) {
        dateFormatter.dateFormat = formatTemplate
        if let locale = locale {
            dateFormatter.locale = Locale(identifier: locale)
        }
        if let timeZone, let zone = Self.zone(timeZone) {
            dateFormatter.timeZone = zone
        }
        super.init(identifier: identifier, title: " ")
        timer = Timer.widgetTimer(every: 1) { [weak self] in self?.updateTime() }
        isBordered = false
        updateTime()
    }

    deinit { timer?.invalidate() }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// An abbreviation such as "UTC", or a name such as "America/New_York". The abbreviation goes first: "EST" is
    /// both, and as a name it has no daylight saving time.
    static func zone(_ name: String) -> TimeZone? {
        TimeZone(abbreviation: name) ?? TimeZone(identifier: name)
    }

    /// Digits all as wide as each other, so the clock and its neighbours do not move as the seconds pass.
    static func clockTitle(_ text: String) -> NSAttributedString {
        let title = NSMutableAttributedString(attributedString: text.defaultTouchbarAttributedString)
        title.addAttribute(.font, value: NSFont.monospacedDigitSystemFont(ofSize: 15, weight: .regular),
                           range: NSRange(location: 0, length: title.length))
        return title
    }

    @objc func updateTime() {
        let text = dateFormatter.string(from: Date())
        guard text != title else { return }
        attributedTitle = Self.clockTitle(text)
    }
}
