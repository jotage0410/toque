import AppKit
import XCTest
@testable import Toque

final class SliderTests: XCTestCase {
    private final class Sink: NSObject {
        @objc func changed(_: Any) {}
    }

    func testSystemValueIsShownWhenTheUserIsNotMovingTheSlider() {
        let slider = CustomSlider()
        slider.maxValue = 100
        slider.showSystemValue(40)
        XCTAssertEqual(slider.floatValue, 40)
    }

    func testSystemValueIsIgnoredRightAfterUserInput() {
        let sink = Sink()
        let slider = CustomSlider()
        slider.maxValue = 100
        slider.target = sink
        slider.action = #selector(Sink.changed(_:))
        slider.floatValue = 70
        // The cell calls sendAction for every movement of the finger.
        _ = slider.sendAction(slider.action, to: slider.target)
        slider.showSystemValue(20)
        XCTAssertEqual(slider.floatValue, 70, "a polled value must not pull the knob away from the finger")
    }

    // Items are replaced on every preset reload. These controllers used to retain themselves through a
    // target/selector timer or CoreAudio listener blocks and kept polling forever.

    func testVolumeSliderIsReleased() {
        weak var weakItem: VolumeViewController?
        autoreleasepool {
            let item = VolumeViewController(identifier: NSTouchBarItem.Identifier("test.volume"))
            weakItem = item
        }
        XCTAssertNil(weakItem)
    }

    func testKeyboardBrightnessSliderIsReleased() {
        weak var weakItem: KeyboardBrightnessViewController?
        autoreleasepool {
            let item = KeyboardBrightnessViewController(identifier: NSTouchBarItem.Identifier("test.keyboard"), refreshInterval: 0.5)
            weakItem = item
        }
        XCTAssertNil(weakItem)
    }

    /// The same for the other items: one left alive per reload is what makes a bar grow for hours.
    /// Not here, for what they do on a real Mac when created: weather, currency and Yandex (network, location),
    /// upnext (calendar permission), music (talks to the players) and the Bluetooth batteries.
    func testEveryItemIsReleased() throws {
        let quick = try JSONDecoder().decode(Source.self, from: Data(#"{"inline": "echo 1"}"#.utf8))
        let child = try XCTUnwrap(Data(#"[{ "type": "staticButton", "title": "A" }]"#.utf8).barItemDefinitions())
        let makers: [(String, (NSTouchBarItem.Identifier) -> NSTouchBarItem?)] = [
            ("staticButton", { CustomButtonTouchBarItem(identifier: $0, title: "A") }),
            ("shellScript", { ShellScriptTouchBarItem(identifier: $0, source: quick, interval: 60) }),
            ("timeButton", { TimeTouchBarItem(identifier: $0, formatTemplate: "HH:mm:ss") }),
            ("battery", { BatteryBarItem(identifier: $0) }),
            ("cpu", { CPUBarItem(identifier: $0, refreshInterval: 60) }),
            ("network", { NetworkBarItem(identifier: $0, units: "dynamic") }),
            ("brightness", { BrightnessViewController(identifier: $0, refreshInterval: 60) }),
            ("inputsource", { InputSourceBarItem(identifier: $0) }),
            ("dnd", { DnDBarItem(identifier: $0) }),
            ("nightShift", { NightShiftBarItem(identifier: $0) }),
            ("darkMode", { DarkModeBarItem(identifier: $0) }),
            ("sidecar", { SidecarBarItem(identifier: $0, deviceName: nil) }),
            ("eject", { EjectBarItem(identifier: $0, volumes: []) }),
            ("pomodoro", { PomodoroBarItem(identifier: $0, workTime: 60, restTime: 60) }),
            ("dock", { AppScrubberTouchBarItem(identifier: $0) }),
            ("space", { SpaceBarItem(identifier: $0) }),
            ("volumeCord", { VolumeCordBarItem(identifier: $0) }),
            ("palco", { PalcoBarItem(identifier: $0) }),
            ("channel", { ChannelBarItem(identifier: $0, channel: "test", placeholder: "test") }),
            ("claudeCode", { ClaudeCodeBarItem(identifier: $0) }),
            ("askClaude", { AskClaudeBarItem(identifier: $0, title: "A", prompt: "{text}", model: nil, input: "none", output: "bar") }),
            ("suggestions", { SuggestionsBarItem(identifier: $0, count: 3) }),
            ("browserTabs", { TabsBarItem(identifier: $0, count: 3) }),
            ("group", { GroupBarItem(identifier: $0, items: child, showsIcon: true) { CustomButtonTouchBarItem(identifier: $0, title: $1.type.identifierBase) } })
        ]
        for (name, make) in makers {
            weak var weakItem: NSTouchBarItem?
            autoreleasepool {
                let item = make(NSTouchBarItem.Identifier("test.\(name)"))
                XCTAssertNotNil(item, name)
                _ = item?.view
                weakItem = item
            }
            // Work already queued may hold the item for a moment.
            let deadline = Date().addingTimeInterval(5)
            while weakItem != nil, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
            XCTAssertNil(weakItem, "\(name) is never released")
        }
    }
}
