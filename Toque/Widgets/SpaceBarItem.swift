import AppKit

/// `"type": "space"`: an empty gap, 16 points wide unless `"width"` says otherwise, to keep a button away from
/// its neighbours so it is not touched by accident (Sleep next to Volume). It draws nothing, takes no touches
/// and VoiceOver skips it. Asked for in MTMR #69.
final class SpaceBarItem: NSCustomTouchBarItem {
    static let defaultWidth: CGFloat = 16

    override init(identifier: NSTouchBarItem.Identifier) {
        super.init(identifier: identifier)
        let gap = NSView()
        gap.translatesAutoresizingMaskIntoConstraints = false
        gap.setAccessibilityElement(false)
        // Below the required width a preset's "width" sets (NSCustomTouchBarItem.setWidth), so that one wins.
        let width = gap.widthAnchor.constraint(equalToConstant: Self.defaultWidth)
        width.priority = .defaultHigh
        width.isActive = true
        view = gap
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
