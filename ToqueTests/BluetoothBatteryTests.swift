import XCTest
import EventKit
@testable import Toque

final class BluetoothBatteryTests: XCTestCase {
    private typealias BB = BluetoothBattery
    private let airPods = "D0:3E:07:CD:30:F2"
    private let caseEntry = "DD:CB:78:6B:84:CF"
    private let mouse = "D5:86:7C:AD:15:0A"

    /// The user's `system_profiler SPBluetoothDataType -json` from 2026-11-14, trimmed to the keys the parser reads.
    /// macOS writes "74 %" with a no-break space (U+00A0).
    private func fixture(airPods: [String: String]? = nil, caseEntry: [String: String]? = nil,
                         connectedExtra: [[String: [String: String]]] = [],
                         notConnectedExtra: [[String: [String: String]]] = []) -> Data {
        let mainAirPods = airPods ?? [
            "device_address": self.airPods,
            "device_batteryLevelCase": "53\u{a0}%",
            "device_batteryLevelLeft": "74\u{a0}%",
            "device_batteryLevelRight": "9\u{a0}%",
            "device_minorType": "Headphones",
            "device_vendorID": "0x004C",
        ]
        let second = caseEntry ?? ["device_address": self.caseEntry, "device_batteryLevelCase": "53\u{a0}%"]
        let root: [String: Any] = ["SPBluetoothDataType": [[
            "controller_properties": ["controller_state": "attrib_on"],
            "device_connected": [["Pro 2": mainAirPods], ["Pro 2": second]] + connectedExtra,
            "device_not_connected": [
                ["MX Keys Mini": ["device_address": "DF:AF:1F:16:D5:62", "device_minorType": "Keyboard", "device_vendorID": "0x046D"]],
                ["MX Master 3S": ["device_address": mouse, "device_minorType": "Mouse", "device_vendorID": "0x046D"]],
            ] + notConnectedExtra,
        ]]]
        return try! JSONSerialization.data(withJSONObject: root)
    }

    func testParsesAirPodsAndMiceFromFixture() throws {
        let devices = BB.parse(fixture())
        let pods = try XCTUnwrap(devices.first { $0.address == airPods })
        XCTAssertEqual(pods.name, "Pro 2")
        XCTAssertEqual(pods.kind, .headphones)
        XCTAssertTrue(pods.isConnected)
        XCTAssertEqual(pods.levels, [.left: 74, .right: 9, .case_: 53])
        let mx = try XCTUnwrap(devices.first { $0.address == mouse })
        XCTAssertEqual(mx.kind, .mouse)
        XCTAssertFalse(mx.isConnected)
        XCTAssertEqual(devices.count, 4)
    }

    func testParsesPercentStrings() {
        XCTAssertEqual(BB.percent("74\u{a0}%"), 74)
        XCTAssertEqual(BB.percent("100%"), 100)
        XCTAssertEqual(BB.percent("5 %"), 5)
        XCTAssertNil(BB.percent(""))
        XCTAssertNil(BB.percent("n/a"))
    }

    func testMissingSideHasNoLevel() {
        // A bud in its case: macOS drops that side's key.
        let devices = BB.parse(fixture(airPods: [
            "device_address": airPods, "device_batteryLevelRight": "9\u{a0}%", "device_minorType": "Headphones",
        ]))
        XCTAssertNil(BB.level(address: airPods, part: .left, in: devices))
        XCTAssertEqual(BB.level(address: airPods, part: .right, in: devices), 9)
    }

    func testCaseFallsBackToEntryWithSameName() {
        let devices = BB.parse(fixture(airPods: [
            "device_address": airPods, "device_batteryLevelLeft": "74\u{a0}%", "device_minorType": "Headphones",
        ]))
        XCTAssertEqual(BB.level(address: airPods, part: .case_, in: devices), 53)
    }

    func testAnyPartFallsBackToEntryWithSameName() {
        // Seen on 2026-11-14: the main entry had only the left bud; right and case came on the second entry,
        // whose address had changed.
        let devices = BB.parse(fixture(
            airPods: ["device_address": airPods, "device_batteryLevelLeft": "65\u{a0}%", "device_minorType": "Headphones"],
            caseEntry: ["device_address": "FD:96:8E:6C:38:94", "device_batteryLevelCase": "34\u{a0}%", "device_batteryLevelRight": "61\u{a0}%"]
        ))
        XCTAssertEqual(BB.readings(address: airPods, parts: [.left, .right, .case_], in: devices).map(\.level), [65, 61, 34])
    }

    func testDisconnectedDeviceHasNoLevel() {
        let devices = BB.parse(fixture(notConnectedExtra: [
            ["Magic Mouse": ["device_address": "AA:BB", "device_minorType": "Mouse", "device_batteryLevelMain": "80\u{a0}%"]],
        ]))
        XCTAssertNil(BB.level(address: "AA:BB", part: .main, in: devices))
    }

    func testMainLevelOfMouse() {
        let devices = BB.parse(fixture(connectedExtra: [
            ["MX Master 3S": ["device_address": mouse, "device_minorType": "Mouse", "device_batteryLevelMain": "61\u{a0}%"]],
        ]))
        XCTAssertEqual(BB.level(address: mouse, part: .main, in: devices), 61)
    }

    func testUnknownBatteryKeyCountsAsMain() {
        // The key for single devices is not verified yet (the MX devices were not connected when this was written).
        let devices = BB.parse(fixture(connectedExtra: [
            ["Keys": ["device_address": "CC:DD", "device_minorType": "Keyboard", "device_batteryLevel": "42\u{a0}%"]],
        ]))
        XCTAssertEqual(BB.level(address: "CC:DD", part: .main, in: devices), 42)
    }

    func testAirPodsPickerOffersOnlyAppleHeadphonesWithoutTheCaseEntry() {
        let names = BB.pickerDevices(BB.parse(fixture()), airPods: true).map(\.address)
        XCTAssertEqual(names, [airPods])
    }

    func testDevicePickerOffersEverythingButAirPods() {
        let devices = BB.parse(fixture(notConnectedExtra: [
            ["Beats Solo": ["device_address": "EE:FF", "device_minorType": "Headphones", "device_vendorID": "0x0059"]],
        ]))
        let names = BB.pickerDevices(devices, airPods: false).map(\.address)
        // Headphones of other makers have one battery and belong here; sorted connected first, then by name.
        XCTAssertEqual(names, ["EE:FF", "DF:AF:1F:16:D5:62", mouse])
    }

    func testAirPodsWidgetShowsTheReportedPartsInOrder() {
        let all = BB.readings(address: airPods, parts: [.left, .right, .case_], in: BB.parse(fixture()))
        XCTAssertEqual(all.map(\.part), [.left, .right, .case_])
        XCTAssertEqual(all.map(\.level), [74, 9, 53])

        // Left bud in the case: it is left out, the rest stays.
        let inCase = BB.readings(address: airPods, parts: [.left, .right, .case_], in: BB.parse(fixture(airPods: [
            "device_address": airPods, "device_batteryLevelRight": "9\u{a0}%", "device_minorType": "Headphones",
        ])))
        XCTAssertEqual(inCase.map(\.part), [.right, .case_])
    }

    // MARK: Charging

    /// IOKit accessory power sources as seen on 2026-11-14 (trimmed): the right bud in the case is charging.
    private let powerSources: [[String: Any]] = [
        ["Type": "InternalBattery", "Name": "InternalBattery-0", "Is Charging": false],
        ["Type": "Accessory Source", "Name": "Pro 2 Case", "Part Identifier": "Case", "Product ID": 8212, "Is Charging": false],
        ["Type": "Accessory Source", "Name": "Pro 2", "Part Identifier": "Left", "Product ID": 8212, "Is Charging": false],
        ["Type": "Accessory Source", "Name": "Pro 2", "Part Identifier": "Right", "Product ID": 8212, "Is Charging": true],
        ["Type": "Accessory Source", "Name": "MX Master 3S", "Product ID": 45108, "Is Charging": true],
    ]

    func testReadsChargingPartsOfAccessories() {
        let sources = BB.chargingSources(powerSources)
        XCTAssertEqual(sources.count, 4) // the Mac's own battery is not an accessory
        XCTAssertEqual(sources.filter(\.isCharging).map(\.part), [.right, .main])
    }

    func testChargingIsMatchedByProductIDAndShownPerPart() {
        let devices = BB.merge(BB.parse(fixture(airPods: [
            "device_address": airPods, "device_batteryLevelLeft": "74\u{a0}%", "device_batteryLevelRight": "9\u{a0}%",
            "device_batteryLevelCase": "53\u{a0}%", "device_minorType": "Headphones", "device_productID": "0x2014",
        ])), charging: BB.chargingSources(powerSources))
        let readings = BB.readings(address: airPods, parts: [.left, .right, .case_], in: devices)
        XCTAssertEqual(readings.map(\.isCharging), [false, true, false])
    }

    func testChargingFallsBackToTheName() {
        // A mouse whose system_profiler entry has no product ID.
        let devices = BB.merge(BB.parse(fixture(connectedExtra: [
            ["MX Master 3S": ["device_address": mouse, "device_minorType": "Mouse", "device_batteryLevelMain": "61\u{a0}%"]],
        ])), charging: BB.chargingSources(powerSources))
        XCTAssertEqual(BB.readings(address: mouse, parts: [.main], in: devices).map(\.isCharging), [true])
    }

    private func airPodsWithProductID() -> [BB.Device] {
        BB.parse(fixture(airPods: [
            "device_address": airPods, "device_batteryLevelLeft": "74\u{a0}%", "device_batteryLevelRight": "9\u{a0}%",
            "device_batteryLevelCase": "53\u{a0}%", "device_minorType": "Headphones", "device_productID": "0x2014",
        ]))
    }

    func testChargingIsKeptWhileItsSourceIsMissing() {
        // Seen live: the sources of the right bud and the case vanish for ~16 s at a time while system_profiler still
        // reports their levels. Missing is not "not charging"; the bolt must not flicker.
        let before = BB.merge(airPodsWithProductID(), charging: BB.chargingSources(powerSources))
        let leftOnly = BB.chargingSources(powerSources.filter { ($0["Part Identifier"] as? String) == "Left" })
        let now = BB.carryCharging(from: before, into: BB.merge(airPodsWithProductID(), charging: leftOnly))
        XCTAssertEqual(BB.readings(address: airPods, parts: [.left, .right, .case_], in: now).map(\.isCharging), [false, true, false])
    }

    func testChargingEndsWhenTheSourceSaysSo() {
        let before = BB.merge(airPodsWithProductID(), charging: BB.chargingSources(powerSources))
        let unplugged = powerSources.map { source -> [String: Any] in
            var copy = source
            copy["Is Charging"] = false
            return copy
        }
        let now = BB.carryCharging(from: before, into: BB.merge(airPodsWithProductID(), charging: BB.chargingSources(unplugged)))
        XCTAssertEqual(BB.readings(address: airPods, parts: [.left, .right, .case_], in: now).map(\.isCharging), [false, false, false])
    }

    func testNoPowerSourcesMeansNotCharging() {
        let devices = BB.merge(BB.parse(fixture()), charging: [])
        XCTAssertEqual(BB.readings(address: airPods, parts: [.left, .right, .case_], in: devices).map(\.isCharging), [false, false, false])
    }

    func testGarbageGivesNoDevices() {
        XCTAssertTrue(BB.parse(Data("x".utf8)).isEmpty)
        XCTAssertTrue(BB.parse(Data("{}".utf8)).isEmpty)
    }

    /// A charging part is green whatever its level, so a low bud on the charger is green rather than red.
    func testTintGreenWhileChargingRedWhenLowOtherwiseNormal() {
        XCTAssertEqual(BB.tint(level: 80, isCharging: true), .charging)
        XCTAssertEqual(BB.tint(level: 5, isCharging: true), .charging)
        XCTAssertEqual(BB.tint(level: 19, isCharging: false), .low)
        XCTAssertEqual(BB.tint(level: 20, isCharging: false), .normal)
        XCTAssertEqual(BB.tint(level: 90, isCharging: false), .normal)
    }
}

final class CPUTests: XCTestCase {
    private func load(_ user: UInt32, _ system: UInt32, _ idle: UInt32, _ nice: UInt32) -> host_cpu_load_info {
        host_cpu_load_info(cpu_ticks: (user, system, idle, nice))
    }

    func testTheShareOfEachKindOfTick() throws {
        let usage = try XCTUnwrap(CPU.usage(from: load(100, 50, 1000, 0), to: load(130, 60, 1060, 0)))
        XCTAssertEqual(usage.user, 30, accuracy: 0.001)
        XCTAssertEqual(usage.system, 10, accuracy: 0.001)
        XCTAssertEqual(usage.idle, 60, accuracy: 0.001)
    }

    func testACounterThatWrapsAroundGivesTheRightDifference() throws {
        // After weeks of uptime the idle counter passes UInt32.max: a plain subtraction would crash.
        // From UInt32.max - 49 to 50 is 100 idle ticks, the same as the 100 user ticks.
        let usage = try XCTUnwrap(CPU.usage(from: load(0, 0, UInt32.max - 49, 0), to: load(100, 0, 50, 0)))
        XCTAssertEqual(usage.user, 50, accuracy: 0.001)
        XCTAssertEqual(usage.idle, 50, accuracy: 0.001)
    }

    func testNoTickBetweenReadingsGivesNothingInsteadOfNaN() {
        XCTAssertNil(CPU.usage(from: load(5, 5, 5, 5), to: load(5, 5, 5, 5)))
    }

    func testReadingsDoNotPileUpReferencesToTheHostPort() {
        func hostReferences() -> mach_port_urefs_t {
            let host = mach_host_self()
            var references: mach_port_urefs_t = 0
            mach_port_get_refs(mach_task_self_, host, MACH_PORT_RIGHT_SEND, &references)
            mach_port_deallocate(mach_task_self_, host)
            return references
        }
        _ = CPU.systemUsage()
        let before = hostReferences()
        for _ in 0..<200 {
            let usage = CPU.systemUsage()
            XCTAssertTrue((0...100).contains(usage.idle), "a percentage, never NaN")
        }
        XCTAssertEqual(hostReferences(), before, "the CPU item reads every few seconds for as long as Toque runs")
    }
}

/// Items that read a web API or a preset value must never stop Toque, whatever comes back.
final class WidgetInputTests: XCTestCase {
    private func data(_ json: String) -> Data { Data(json.utf8) }

    func testCurrencyReadsTheRateAndShrugsAtAnythingElse() throws {
        let answer = #"{"data": {"currency": "BTC", "rates": {"USD": "97123.5", "BRL": "601234.1"}}}"#
        XCTAssertEqual(try XCTUnwrap(CurrencyBarItem.rate(in: data(answer), to: "USD")), 97123.5, accuracy: 0.5)
        XCTAssertNil(CurrencyBarItem.rate(in: data(#"[1, 2, 3]"#), to: "USD"), "a list used to crash on as!")
        XCTAssertNil(CurrencyBarItem.rate(in: data(#"{"errors": [{"id": "not_found"}]}"#), to: "USD"))
        XCTAssertNil(CurrencyBarItem.rate(in: data("<html>captive portal</html>"), to: "USD"))
        XCTAssertNil(CurrencyBarItem.rate(in: data(answer), to: "XYZ"))
    }

    func testCurrencyURLSurvivesAStrayCharacterInThePreset() throws {
        let url = try XCTUnwrap(CurrencyBarItem.ratesURL(from: "BTC "), "URL(string:)! used to crash here")
        XCTAssertEqual(url.absoluteString, "https://api.coinbase.com/v2/exchange-rates?currency=BTC")
        XCTAssertNotNil(CurrencyBarItem.ratesURL(from: "B T&C"))
    }

    func testWeatherReadsTheTemperatureAndAnEmptyListIsNoCrash() throws {
        let answer = #"{"main": {"temp": 27.8}, "weather": [{"icon": "02d", "main": "Clouds"}]}"#
        let reading = try XCTUnwrap(WeatherBarItem.reading(in: data(answer)))
        XCTAssertEqual(reading.temperature, 27)
        XCTAssertEqual(reading.icon, "02d")
        XCTAssertEqual(WeatherBarItem.reading(in: data(#"{"main": {"temp": 3}, "weather": []}"#))?.icon, .some(nil),
                       "weather[0] on an empty list used to crash")
        XCTAssertEqual(WeatherBarItem.reading(in: data(#"{"main": {"temp": 3}, "weather": [{"main": "Rain"}]}"#))?.temperature, 3,
                       "no icon used to crash on as! String")
        XCTAssertNil(WeatherBarItem.reading(in: data(#"{"cod": 401, "message": "Invalid API key"}"#)))
        XCTAssertNil(WeatherBarItem.reading(in: data(#"{"main": {"temp": 1e300}}"#)), "Int(1e300) traps")
        XCTAssertNotNil(WeatherBarItem.weatherURL(latitude: -12.97, longitude: -38.5, units: "metric ", key: "a b"))
    }

    /// The editor said an empty key used a built-in one, which does not exist: the hourglass stayed for ever.
    func testWeatherWithoutAKeyComesFromOpenMeteo() throws {
        let url = try XCTUnwrap(WeatherBarItem.weatherURL(latitude: -12.970123, longitude: -38.454561, units: "metric", key: "")).absoluteString
        XCTAssertTrue(url.hasPrefix("https://api.open-meteo.com/v1/forecast?latitude=-12.97&longitude=-38.45&"), url)
        XCTAssertTrue(url.hasSuffix("temperature_unit=celsius"), url)
        XCTAssertTrue(try XCTUnwrap(WeatherBarItem.weatherURL(latitude: 1, longitude: 2, units: "imperial", key: " ")).absoluteString
            .hasSuffix("temperature_unit=fahrenheit"))
        XCTAssertEqual(WeatherBarItem.weatherURL(latitude: 1, longitude: 2, units: "metric", key: "abc")?.host, "api.openweathermap.org")

        let answer = #"{"latitude":-12.9,"current_units":{"temperature_2m":"°C"},"current":{"time":"2026-12-22T15:15","interval":900,"temperature_2m":31.1,"weather_code":0,"is_day":1}}"#
        let reading = try XCTUnwrap(WeatherBarItem.reading(in: data(answer)))
        XCTAssertEqual(reading.temperature, 31)
        XCTAssertEqual(reading.icon, "01d")
        XCTAssertNil(WeatherBarItem.reading(in: data(#"{"error": true, "reason": "Cannot initialize"}"#)))
        XCTAssertEqual(WeatherBarItem.openWeatherIcon(weatherCode: 1, day: false), "01n")
        XCTAssertNil(WeatherBarItem.openWeatherIcon(weatherCode: 12, day: true))
        for code in [0, 1, 2, 3, 45, 48, 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 71, 73, 75, 77, 80, 81, 82, 85, 86, 95, 96, 97, 99] {
            let icon = WeatherBarItem.openWeatherIcon(weatherCode: code, day: true)
            XCTAssertNotNil(icon.flatMap(IconLibrary.weatherIcon(openWeatherCode:)), "no icon for \(code)")
        }
    }

    func testAWrongKeyOrCurrencyIsToldApartFromNoAnswerYet() {
        XCTAssertTrue(WeatherBarItem.refusesKey(data(#"{"cod":401, "message": "Invalid API key."}"#)))
        XCTAssertFalse(WeatherBarItem.refusesKey(data(#"{"cod": 429, "message": "too many"}"#)))
        XCTAssertFalse(WeatherBarItem.refusesKey(data("<html>captive portal</html>")))

        let rates = #"{"data": {"currency": "BTC", "rates": {"USD": "97123.5"}}}"#
        let refused = #"{"error":"base currency not recognized","code":3,"message":"base currency not recognized"}"#
        XCTAssertEqual(CurrencyBarItem.unknownCode(in: data(refused), from: "DOLAR", to: "BRL"), "DOLAR")
        XCTAssertEqual(CurrencyBarItem.unknownCode(in: data(rates), from: "BTC", to: "REAL"), "REAL")
        XCTAssertNil(CurrencyBarItem.unknownCode(in: data(rates), from: "BTC", to: "USD"))
        XCTAssertNil(CurrencyBarItem.unknownCode(in: data("<html>captive portal</html>"), from: "BTC", to: "USD"))
    }

    /// A tap of the preset's on the CPU item opened Activity Monitor as well.
    func testATapOfThePresetReplacesTheItemsOwn() {
        let item = CustomButtonTouchBarItem(identifier: .init("tap"), title: "A")
        var told: [String] = []
        item.defaultTap = { told.append("item") }
        item.callActions(for: .singleTap)
        XCTAssertEqual(told, ["item"])
        item.callActions(for: .longTap)
        item.actions.append(ItemAction(trigger: .singleTap) { told.append("preset") })
        item.callActions(for: .singleTap)
        XCTAssertEqual(told, ["item", "preset"])
    }

    func testOnlyARequestThatNeverGotThereIsTriedAgain() {
        XCTAssertTrue(NetworkRetry.isWorthIt(URLError(.notConnectedToInternet)))
        XCTAssertTrue(NetworkRetry.isWorthIt(URLError(.timedOut)))
        XCTAssertFalse(NetworkRetry.isWorthIt(URLError(.cancelled)), "a newer request took its place")
    }

    func testARefreshIntervalOfZeroOrLessIsNoLoop() throws {
        let json = #"[{"type": "cpu", "refreshInterval": 0}, {"type": "shellScriptTitledButton", "source": {"inline": "date"}, "refreshInterval": -5}, {"type": "cpu", "refreshInterval": 3}]"#
        let items = try JSONDecoder().decode([BarItemDefinition].self, from: data(json))
        guard case let .cpu(zero) = items[0].type, case let .shellScriptTitledButton(_, negative) = items[1].type,
              case let .cpu(three) = items[2].type else { return XCTFail("decoded as other types") }
        XCTAssertEqual(zero, ItemType.shortestRefresh)
        XCTAssertEqual(negative, ItemType.shortestRefresh)
        XCTAssertEqual(three, 3, "a sensible value is kept")
    }
}

final class UpNextPermissionTests: XCTestCase {
    /// MTMR #390: once Calendar access was granted, the item asked no more and stayed blank on every launch after.
    func testAnAppAlreadyAllowedReadsTheCalendarWithoutAskingAgain() {
        if #available(macOS 14.0, *) {
            XCTAssertTrue(UpNextCalenderSource.canRead(.fullAccess))
            XCTAssertFalse(UpNextCalenderSource.canRead(.writeOnly), "write-only access cannot read events")
        }
        XCTAssertTrue(UpNextCalenderSource.canRead(EKAuthorizationStatus(rawValue: 3)!), "the old authorized, the same value")
        XCTAssertFalse(UpNextCalenderSource.canRead(.notDetermined))
        XCTAssertFalse(UpNextCalenderSource.canRead(.denied))
        XCTAssertFalse(UpNextCalenderSource.canRead(.restricted))
    }
}

/// A channel without a placeholder is on the bar only while it has a value (MTMR #36, "show an item when...").
final class ChannelVisibilityTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("toque-channels-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func settle() { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }

    func testAChannelWithoutAPlaceholderShowsOnlyWhileItHasAValue() {
        let channels = Channels(folder: folder)
        let item = ChannelBarItem(identifier: .init("vpn-test"), channel: "vpn", placeholder: "", channels: channels)
        settle()
        XCTAssertTrue(item.hidesEmptyOutput, "nothing set yet: off the bar")

        channels.set("vpn", ["title": "VPN", "icon": "lock.fill"])
        settle()
        XCTAssertFalse(item.hidesEmptyOutput)
        XCTAssertEqual(item.title, "VPN")

        channels.clear("vpn")
        settle()
        XCTAssertTrue(item.hidesEmptyOutput, "toque clear takes it away again")
    }

    func testAChannelWithAPlaceholderStaysOnTheBar() {
        let channels = Channels(folder: folder)
        let item = ChannelBarItem(identifier: .init("deploy-test"), channel: "deploy", placeholder: "deploy", channels: channels)
        settle()
        XCTAssertFalse(item.hidesEmptyOutput)
        XCTAssertEqual(item.title, "deploy")
    }

    func testAnExpiredValueTakesTheItemAway() {
        let channels = Channels(folder: folder)
        let item = ChannelBarItem(identifier: .init("toast-test"), channel: "toast", placeholder: "", channels: channels)
        channels.set("toast", ["title": "Saved", "expires": 0.1])
        settle()
        XCTAssertFalse(item.hidesEmptyOutput)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertTrue(item.hidesEmptyOutput)
    }
}

final class DockFilterTests: XCTestCase {
    func testTheFilterCanLeaveOutAFewAppsAndReadsTheWholeName() throws {
        let except = try NSRegularExpression(pattern: "^(?!(Finder|Mail|Music)$)")
        XCTAssertFalse(AppScrubberTouchBarItem.shows("Finder", filter: except))
        XCTAssertTrue(AppScrubberTouchBarItem.shows("Safari", filter: except))
        XCTAssertTrue(AppScrubberTouchBarItem.shows("Finder Helper", filter: except), "only the exact names")

        // Counted in characters, "Café 🎵 Player" was searched without its last letters.
        let player = try NSRegularExpression(pattern: "Player$")
        XCTAssertTrue(AppScrubberTouchBarItem.shows("Café 🎵 Player", filter: player))
    }
}

/// Builds from the source said 0.29.1, inherited from MTMR: only the release workflow wrote the version.
final class AppVersionTests: XCTestCase {
    func testABuildFromTheSourceSaysTheNewestVersionOfTheChangelog() throws {
        let info = try XCTUnwrap(Bundle.main.infoDictionary)
        let version = try XCTUnwrap(info["CFBundleShortVersionString"] as? String)
        let build = try XCTUnwrap(info["CFBundleVersion"] as? String)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(Int(build), "not a number: \(build)"), 1000)
        try XCTSkipIf(version == "0.0.0-dev", "built straight with Xcode, not with ./build.sh")

        let changelog = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("CHANGELOG.md")
        let heading = try XCTUnwrap(String(contentsOf: changelog, encoding: .utf8).components(separatedBy: "\n")
            .first { $0.range(of: "^## \\[[0-9]", options: .regularExpression) != nil })
        XCTAssertTrue(heading.hasPrefix("## [\(version)]"), "\(version) is not the version of \"\(heading)\"")
    }
}

/// MTMR #218: every interface was added up, so a VPN's traffic counted twice.
final class NetworkTrafficTests: XCTestCase {
    private typealias Bytes = NetworkTraffic.Bytes

    func testOnlyTheNetworkPortsCount() {
        for port in ["en0", "en1", "en12"] { XCTAssertTrue(NetworkTraffic.isPort(port), port) }
        for other in ["lo0", "utun4", "awdl0", "llw0", "bridge0", "ap1", "anpi0", "vmenet0", "en", "en0a", ""] {
            XCTAssertFalse(NetworkTraffic.isPort(other), other)
        }
    }

    func testTheSpeedAddsThePortsAndDividesByTheTime() {
        let old = ["en0": Bytes(received: 1000, sent: 100), "en5": Bytes(received: 0, sent: 0)]
        let new = ["en0": Bytes(received: 5000, sent: 300), "en5": Bytes(received: 2000, sent: 200)]
        XCTAssertEqual(NetworkTraffic.speed(from: old, to: new, seconds: 2), Bytes(received: 3000, sent: 200))
        XCTAssertEqual(NetworkTraffic.speed(from: old, to: new, seconds: 0), Bytes(received: 0, sent: 0))
    }

    func testAPortThatAppearsOrStartsAgainIsNoSpike() {
        let old = ["en0": Bytes(received: 9_000_000, sent: 9_000_000)]
        let new = ["en0": Bytes(received: 10, sent: 10), "en7": Bytes(received: 8_000_000, sent: 8_000_000)]
        XCTAssertEqual(NetworkTraffic.speed(from: old, to: new, seconds: 1), Bytes(received: 0, sent: 0))
    }

    /// The system's counter has 32 bits for an app: it goes around every 4 GB, in a big download too.
    func testTheCounterGoingAroundIsStillCounted() {
        let old = ["en0": Bytes(received: 4_294_967_000, sent: 50)]
        let new = ["en0": Bytes(received: 704, sent: 60)]
        XCTAssertEqual(NetworkTraffic.speed(from: old, to: new, seconds: 1), Bytes(received: 1000, sent: 10))
    }

    func testTheSystemAnswersWithPortsOnly() throws {
        let counters = try XCTUnwrap(NetworkTraffic.counters())
        XCTAssertTrue(counters.keys.allSatisfy(NetworkTraffic.isPort), "\(counters.keys)")
    }
}

final class ClockTests: XCTestCase {
    /// MTMR #180: the clock and its neighbours moved every second.
    func testTheClockKeepsItsWidth() {
        let widths = Set(["11:11:11", "20:48:00", "05:37:29"].map { TimeTouchBarItem.clockTitle($0).size().width })
        XCTAssertEqual(widths.count, 1, "\(widths)")
    }

    func testATimeZoneIsANameOrAnAbbreviation() throws {
        XCTAssertEqual(TimeTouchBarItem.zone("America/New_York")?.identifier, "America/New_York")
        XCTAssertEqual(TimeTouchBarItem.zone("UTC")?.secondsFromGMT(), 0)
        XCTAssertNil(TimeTouchBarItem.zone("Nowhere/Land"))
        XCTAssertEqual(TimeTouchBarItem.zone("EST"), TimeZone(abbreviation: "EST"), "as presets already had it")

        let tokyo = TimeTouchBarItem(identifier: .init("clock-test"), formatTemplate: "HH", timeZone: "Asia/Tokyo")
        let formatter = DateFormatter()
        formatter.dateFormat = "HH"
        formatter.timeZone = TimeZone(secondsFromGMT: 9 * 3600)
        tokyo.updateTime()
        XCTAssertEqual(tokyo.title, formatter.string(from: Date()))
    }
}

/// MTMR #255: with three input sources, a tap only went back and forth between the first two.
final class InputSourceOrderTests: XCTestCase {
    func testATapGoesThroughEverySource() {
        let sources = ["en", "ru", "fr"]
        var visited = ["en"]
        for _ in 0..<3 { visited.append(InputSourceBarItem.next(after: visited.last!, in: sources) ?? "nothing") }
        XCTAssertEqual(visited, ["en", "ru", "fr", "en"])
    }

    func testOneSourceOrAnUnknownOne() {
        XCTAssertNil(InputSourceBarItem.next(after: "en", in: ["en"]))
        XCTAssertNil(InputSourceBarItem.next(after: "en", in: []))
        XCTAssertEqual(InputSourceBarItem.next(after: "gone", in: ["en", "ru"]), "en")
    }
}

/// Script buttons ran one at a time: a slow one held back all the others.
final class ShellScriptQueueTests: XCTestCase {
    func testASlowScriptDoesNotHoldTheOthers() throws {
        let started = Date()
        let slow = try XCTUnwrap(ShellScriptTouchBarItem(identifier: .init("slow"), source: try Source.inline("sleep 9; echo slow"), interval: 60))
        let quick = try XCTUnwrap(ShellScriptTouchBarItem(identifier: .init("quick"), source: try Source.inline("echo quick"), interval: 60))
        let arrived = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in quick.attributedTitle.string == "quick" }, object: nil)
        wait(for: [arrived], timeout: 10)
        XCTAssertLessThan(Date().timeIntervalSince(started), 7)
        XCTAssertNotEqual(slow.attributedTitle.string, "slow")
    }
}

private extension Source {
    static func inline(_ script: String) throws -> Source {
        try JSONDecoder().decode(Source.self, from: JSONEncoder().encode(["inline": script]))
    }
}
