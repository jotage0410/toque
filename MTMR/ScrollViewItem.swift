import Foundation

class ScrollViewItem: NSCustomTouchBarItem/*, NSGestureRecognizerDelegate*/ {

    init(identifier: NSTouchBarItem.Identifier, items: [NSTouchBarItem]) {
        super.init(identifier: identifier)
        let views = items.compactMap { $0.view }
        let stackView = NSStackView(views: views)
        // Rings (Elástica) need air between them; the plain buttons sit 1 pt apart as before.
        stackView.spacing = TouchBarMotion.style == .elastica ? 6 : TouchBarMetrics.stackSpacing
        stackView.orientation = .horizontal
        let scrollView = NSScrollView(frame: CGRect(origin: .zero, size: stackView.fittingSize))
        scrollView.documentView = stackView
        // Transparent, so the theme's bar background shows through the centre too (it drew black over it).
        scrollView.drawsBackground = false
        scrollView.contentView.drawsBackground = false
        view = scrollView
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

}
