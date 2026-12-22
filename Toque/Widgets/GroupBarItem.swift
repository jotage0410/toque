//
//  GroupBarItem.swift
//  Toque
//
//  Created by Daniel Apatin on 11.05.2018.
//  Copyright © 2018 Anton Palgunov. All rights reserved.
//
// Group children are shared by the hardware and any open editor. The weak cache lets
// a preview-only child stop as soon as its last consumer releases it.
import Cocoa
import os.log

final class GroupBarItem: NSPopoverTouchBarItem, NSTouchBarDelegate, NSGestureRecognizerDelegate {
    private let definitions: [BarItemDefinition]
    private let makeItem: (NSTouchBarItem.Identifier, BarItemDefinition) -> NSTouchBarItem?
    private let children = NSMapTable<NSNumber, NSTouchBarItem>.strongToWeakObjects()
    weak var parentGroup: GroupBarItem?
    var sourcePath: [Int] = []

    private var hardwareItems: [NSTouchBarItem.Identifier: NSTouchBarItem] = [:]
    private var scrollArea: ScrollViewItem?
    var layoutAnchor: NSView? {
        let center = scrollArea?.view
        if center?.window != nil { return center }
        return hardwareItems.values.lazy.compactMap { $0.view }.first { $0.window != nil } ?? center
    }

    /// `"style": "icon"`: the group is shown as a borderless icon button like the other icon buttons.
    /// Otherwise the system's titled button (light background) is kept, as before.
    let showsIcon: Bool

    /// The preset's "image". Without one an icon group shows the folder icon.
    var iconImage: NSImage? {
        didSet { updateCollapsedRepresentation() }
    }

    /// The preset's "label": what VoiceOver says for the group's button when it shows only an image.
    var spokenLabel: String? {
        didSet { (iconButton?.view ?? collapsedRepresentation).setAccessibilityLabel(spokenName) }
    }

    private var spokenName: String { spokenLabel ?? collapsedRepresentationLabel }

    override var collapsedRepresentationLabel: String {
        didSet {
            iconButton?.view.setAccessibilityLabel(spokenName)
            if styleButton != nil, !showsIcon { iconButton?.title = collapsedRepresentationLabel }
        }
    }

    /// The preset's "width". An icon group has a width of its own (32 points), which used to win over it.
    var width: CGFloat? {
        didSet {
            if showsIcon || styleButton != nil {
                updateCollapsedRepresentation()
            } else if let width {
                setWidth(value: width)
            }
        }
    }

    private var iconButton: CustomButtonTouchBarItem?

    /// Set when the preset styles the group (background, colours, outline): the group is then drawn as an Toque
    /// button in both styles, since the system's titled button ignores those. The closure styles that button.
    private var styleButton: ((CustomButtonTouchBarItem) -> Void)?
    private var styledWidth: CGFloat?

    /// Draws the collapsed group as a styled Toque button: its title and/or image, then `style` on top.
    func applyStyle(width: CGFloat?, _ style: @escaping (CustomButtonTouchBarItem) -> Void) {
        styleButton = style
        styledWidth = width
        updateCollapsedRepresentation()
    }

    /// The open group, as one item laid out like the main bar (left, scrolling centre, right). One view spanning
    /// the whole bar is what lets a tap on the free space be noticed at all; separate items leave gaps that
    /// belong to no view.
    private var groupView: BasicView?
    /// The open group's view, for the opening animation.
    var contentView: NSView? { groupView?.view }
    private var groupViewIdentifier = NSTouchBarItem.Identifier("io.github.jotage0410.toque.groupView.".appending(UUID().uuidString))
    private var itemViews: [NSView] = []
    private var emptySpaceTap: TouchTapRecognizer?

    init(identifier: NSTouchBarItem.Identifier, items: [BarItemDefinition], showsIcon: Bool = false,
         makeItem: @escaping (NSTouchBarItem.Identifier, BarItemDefinition) -> NSTouchBarItem?) {
        definitions = items
        self.makeItem = makeItem
        self.showsIcon = showsIcon
        super.init(identifier: identifier)
        popoverTouchBar.delegate = self
        updateCollapsedRepresentation()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// For an icon group, replaces the system's titled button with an icon button that opens the group.
    /// Set last: `CustomButtonTouchBarItem` builds a new view whenever its image or border changes.
    private func updateCollapsedRepresentation() {
        guard showsIcon || styleButton != nil else { return }
        let button: CustomButtonTouchBarItem
        if let existing = iconButton {
            button = existing
        } else {
            button = CustomButtonTouchBarItem(identifier: NSTouchBarItem.Identifier(identifier.rawValue + ".icon"), title: "")
            button.actions.append(ItemAction(trigger: .singleTap) { [weak self] in self?.showPopover(nil) })
            iconButton = button
        }
        if let style = styleButton {
            // The plain icon group made the button borderless; a styled one draws its background.
            button.isBordered = true
            if !showsIcon { button.title = collapsedRepresentationLabel }
            button.image = iconImage ?? (showsIcon ? IconLibrary.image(named: "folder", fallback: NSImage(named: NSImage.touchBarFolderTemplateName)) : nil)
            style(button)
            fixWidth(of: button, to: styledWidth ?? width ?? (showsIcon ? 64 : nil))
        } else {
            button.isBordered = false
            button.image = iconImage ?? IconLibrary.image(named: "folder", fallback: NSImage(named: NSImage.touchBarFolderTemplateName))
            fixWidth(of: button, to: width ?? 32)
        }
        button.view.setAccessibilityLabel(spokenName)
        collapsedRepresentation = button.view
    }

    /// Replaces the fixed widths set before (the icon group's 32 pt, an earlier preset width).
    private func fixWidth(of button: CustomButtonTouchBarItem, to width: CGFloat?) {
        button.view.constraints.filter { $0.firstAttribute == .width && $0.secondItem == nil }.forEach { $0.isActive = false }
        if let width { button.setWidth(value: width) }
    }

    /// "volume" or "brilho" when the group holds the volume or brightness slider (the palco shows its level).
    var levelKind: String? {
        for definition in definitions {
            if case .volume = definition.type { return "volume" }
            if case .brightness = definition.type { return "brilho" }
        }
        return nil
    }

    func child(at index: Int) -> NSTouchBarItem? {
        guard definitions.indices.contains(index) else { return nil }
        let key = NSNumber(value: index)
        if let child = children.object(forKey: key) { return child }
        let definition = definitions[index]
        let identifier = NSTouchBarItem.Identifier(definition.type.identifierBase + UUID().uuidString)
        guard let child = makeItem(identifier, definition) else { return nil }
        if let group = child as? GroupBarItem {
            group.sourcePath = sourcePath + [index]
            group.parentGroup = self
        }
        children.setObject(child, forKey: key)
        return child
    }

    @objc override func showPopover(_ sender: Any?) {
        TouchBarController.shared.presentGroup(self)
    }

    func install(on bar: NSTouchBar) {
        var left: [NSTouchBarItem] = []
        var center: [NSTouchBarItem] = []
        var right: [NSTouchBarItem] = []
        var retained: [NSTouchBarItem.Identifier: NSTouchBarItem] = [:]
        for (index, definition) in definitions.enumerated() {
            guard let item = child(at: index) else { continue }
            retained[item.identifier] = item
            switch definition.align {
            case .left: left.append(item)
            case .center: center.append(item)
            case .right: right.append(item)
            }
        }
        hardwareItems = retained
        let area = ScrollViewItem(identifier: .init("io.github.jotage0410.toque.scrollArea." + UUID().uuidString), items: center)
        scrollArea = area

        // The scroll area takes only the width of its items (it may shrink and scroll when space is short). The free
        // rest goes to an empty view instead: a scroll view handles touches itself for scrolling, so a tap on its
        // empty part never reached the close recognizer (first test on the device).
        let contentWidth = (area.view as? NSScrollView)?.documentView?.fittingSize.width ?? 0
        let fitContent = area.view.widthAnchor.constraint(equalToConstant: contentWidth)
        fitContent.priority = .defaultHigh
        fitContent.isActive = true
        // Free space on both sides of the centre items, equally wide, so they sit in the middle of the bar
        // (they used to stick to the left, all the free space after them).
        func makeEmptySpace() -> NSCustomTouchBarItem {
            let item = NSCustomTouchBarItem(identifier: NSTouchBarItem.Identifier("io.github.jotage0410.toque.groupEmptySpace.".appending(UUID().uuidString)))
            let view = NSView()
            view.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
            view.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
            item.view = view
            return item
        }
        let leadingSpace = makeEmptySpace()
        let trailingSpace = makeEmptySpace()

        groupViewIdentifier = NSTouchBarItem.Identifier("io.github.jotage0410.toque.groupView.".appending(UUID().uuidString))
        let groupView = BasicView(identifier: groupViewIdentifier, items: left + [leadingSpace, area, trailingSpace] + right, swipeItems: [])
        trailingSpace.view.widthAnchor.constraint(equalTo: leadingSpace.view.widthAnchor).isActive = true
        groupView.legacyGesturesEnabled = AppSettings.multitouchGestures
        TouchBarController.shared.theme.applyBarBackground(to: groupView.view)
        itemViews = (left + center + right).compactMap(\.view)
        installEmptySpaceTap(on: groupView.view)
        self.groupView = groupView

        bar.delegate = self
        bar.defaultItemIdentifiers = []
        bar.defaultItemIdentifiers = [groupViewIdentifier]
    }

    func releaseHardwareItems() {
        scrollArea = nil
        groupView = nil
        itemViews = []
        emptySpaceTap = nil
        hardwareItems.removeAll()
    }

    // MARK: Closing with a tap next to the buttons

    private func installEmptySpaceTap(on view: NSView) {
        let tap = TouchTapRecognizer { [weak self] in self?.emptySpaceTapped() }
        tap.allowedTouchTypes = .direct
        tap.delegate = self
        // The bar on screen has no NSTouch to filter in the delegate: the click's point is checked instead.
        tap.acceptsPoint = { [weak self, weak view] point in
            guard let self = self, let view = view else { return false }
            return !self.isOnItem(point, in: view)
        }
        view.addGestureRecognizer(tap)
        emptySpaceTap = tap
    }

    /// Whether a point of the group view lies on one of the group's items (buttons, sliders, widgets).
    private func isOnItem(_ point: NSPoint, in view: NSView) -> Bool {
        itemViews.contains { item in
            item.superview != nil && item.convert(item.bounds, to: view).contains(point)
        }
    }

    /// Touches on an item never reach this recognizer, so the item's own taps, long presses and slider drags
    /// work exactly as before.
    func gestureRecognizer(_ gestureRecognizer: NSGestureRecognizer, shouldReceive touch: NSTouch) -> Bool {
        guard gestureRecognizer === emptySpaceTap, let view = gestureRecognizer.view else { return true }
        return !isOnItem(touch.location(in: view), in: view)
    }

    private func emptySpaceTapped() {
        os_log("Toque group: tap on free space: closing", log: .default, type: .default)
        HapticFeedback.instance.tap(type: .back)
        TouchBarController.shared.closeGroup()
    }

    // MARK: NSTouchBarDelegate

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        if identifier == groupViewIdentifier { return groupView }
        if identifier == scrollArea?.identifier { return scrollArea }
        return hardwareItems[identifier]
    }
}

/// A one-finger tap from Touch Bar touches. AppKit's NSClickGestureRecognizer does not recognize direct touches
/// (on the device the touches arrived, but its action never fired), so this reacts to the touch events itself,
/// like Toque's button recognizers do. A finger that moves more than 10 pt is a swipe or scroll, not a tap.
final class TouchTapRecognizer: NSGestureRecognizer, PointerTouchRecognizer {
    private let onTap: () -> Void
    private var start: NSPoint?
    /// The bar on screen: whether a click at this point (in the view) is a tap for this recognizer.
    var acceptsPoint: ((NSPoint) -> Bool)?

    init(onTap: @escaping () -> Void) {
        self.onTap = onTap
        super.init(target: nil, action: nil)
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func touches(_ event: NSEvent) -> Set<NSTouch> {
        guard let view = view else { return [] }
        return event.touches(matching: .any, in: view)
    }

    override func touchesBegan(with event: NSEvent) {
        super.touchesBegan(with: event)
        let all = touches(event)
        // More than one finger: a swipe gesture, not a tap.
        start = all.count == 1 ? all.first.map { $0.location(in: view) } : nil
    }

    override func touchesMoved(with event: NSEvent) {
        super.touchesMoved(with: event)
        guard let start = start, let touch = touches(event).first else { return }
        if abs(touch.location(in: view).x - start.x) > 10 { self.start = nil }
    }

    override func touchesCancelled(with event: NSEvent) {
        super.touchesCancelled(with: event)
        start = nil
    }

    override func touchesEnded(with event: NSEvent) {
        super.touchesEnded(with: event)
        if start != nil { onTap() }
        start = nil
    }

    // MARK: The bar on screen: the same tap with the mouse

    func pointerAccepts(_ point: NSPoint) -> Bool {
        acceptsPoint?(point) ?? true
    }

    func pointerBegan(at point: NSPoint) {
        start = point
    }

    func pointerMoved(at point: NSPoint) {
        guard let start = start else { return }
        if abs(point.x - start.x) > 10 { self.start = nil }
    }

    func pointerEnded(at _: NSPoint, cancelled: Bool) {
        if start != nil, !cancelled { onTap() }
        start = nil
    }
}
