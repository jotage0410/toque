import AppKit
import XCTest
@testable import Toque

final class TouchBarVisibilityTests: XCTestCase {
    /// The centre of the bar is a stack view inside a scroll view whose frame is set once, from the size at
    /// creation (ScrollViewItem). A widget that starts hidden and appears with its first value must widen it,
    /// or it is clipped.
    func testShowingAViewWidensTheScrollingStack() {
        let widget = NSView()
        widget.translatesAutoresizingMaskIntoConstraints = false
        widget.widthAnchor.constraint(equalToConstant: 40).isActive = true
        widget.heightAnchor.constraint(equalToConstant: 30).isActive = true
        widget.isHidden = true
        let stack = NSStackView(views: [widget])
        let scroll = NSScrollView(frame: CGRect(origin: .zero, size: stack.fittingSize))
        scroll.documentView = stack
        XCTAssertEqual(stack.frame.width, 0)

        widget.setShownInBar(true)
        XCTAssertFalse(widget.isHidden)
        XCTAssertEqual(stack.frame.width, 40)

        widget.setShownInBar(false)
        XCTAssertTrue(widget.isHidden)
        XCTAssertEqual(stack.frame.width, 0)
    }

    func testAViewOutsideAScrollAreaIsOnlyShown() {
        let widget = NSView()
        widget.isHidden = true
        widget.setShownInBar(true)
        XCTAssertFalse(widget.isHidden)
    }

    // MARK: Stepping aside while typing

    func testTextFieldsCountAsTypingButPasswordsAndButtonsDoNot() {
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXTextField", subrole: nil) { false })
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXTextArea", subrole: nil) { false })
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXComboBox", subrole: nil) { false })
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXTextField", subrole: "AXSearchField") { false })
        XCTAssertFalse(TypingWatcher.isTextInput(role: "AXTextField", subrole: "AXSecureTextField") { true },
                       "no suggestions in a password field")
        XCTAssertFalse(TypingWatcher.isTextInput(role: "AXButton", subrole: nil) { true })
        XCTAssertFalse(TypingWatcher.isTextInput(role: "AXList", subrole: nil) { false })
        XCTAssertTrue(TypingWatcher.isTextInput(role: "AXGroup", subrole: nil) { true }, "a rich editor with an editable value")
    }

    func testTypingStepsAsideExceptInAnAppTheBarHasButtonsFor() {
        XCTAssertTrue(TouchBarController.stepsAside(appUsesOwnTouchBar: false, typing: true, barHasButtonsForApp: false),
                      "typing in an app without buttons of its own: make way for the suggestions")
        XCTAssertFalse(TouchBarController.stepsAside(appUsesOwnTouchBar: false, typing: true, barHasButtonsForApp: true),
                       "typing in Word with B I U on the bar: the bar stays")
        XCTAssertFalse(TouchBarController.stepsAside(appUsesOwnTouchBar: false, typing: false, barHasButtonsForApp: false))
        XCTAssertTrue(TouchBarController.stepsAside(appUsesOwnTouchBar: true, typing: false, barHasButtonsForApp: true),
                      "an app set to use its own Touch Bar always gets it")
    }

    func testMatchAppIdIsSearchedAnywhereInTheBundleIdentifier() {
        XCTAssertTrue(TouchBarController.appId("com.apple.FinalCut", matches: "FinalCut"))
        XCTAssertTrue(TouchBarController.appId("com.apple.FinalCutTrial", matches: #"com\.apple\.FinalCut"#))
        XCTAssertTrue(TouchBarController.appId("com.blackmagic-design.DaVinciResolve", matches: "FinalCut|DaVinciResolve"))
        XCTAssertFalse(TouchBarController.appId("com.apple.Safari", matches: "FinalCut"))
        XCTAssertFalse(TouchBarController.appId("com.apple.Safari", matches: "("), "an invalid pattern matches nothing")
    }

    func testOnlyABurstOfKeysMeansTyping() {
        XCTAssertFalse(TypingWatcher.burstMeansTyping(keysInLastSecond: 1), "a shortcut")
        XCTAssertFalse(TypingWatcher.burstMeansTyping(keysInLastSecond: 2))
        XCTAssertTrue(TypingWatcher.burstMeansTyping(keysInLastSecond: 3))
    }
}
