//
//  PresetLibraryTests.swift
//  ToqueTests
//
//  The built-in presets (Toque/Presets, offered by the welcome window and the Presets menu) and the rule that
//  applying one never loses the current items.json.
//

import SwiftUI
import XCTest
@testable import Toque

final class PresetLibraryTests: XCTestCase {
    private var directory: URL!
    private var target: URL { directory.appendingPathComponent("items.json") }

    private static let sourceFolder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Toque/Presets")

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    private func date(_ hour: Int, _ minute: Int) throws -> Date {
        try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: hour, minute: minute)))
    }

    private func backups() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.contains(".backup-") }.sorted()
    }

    // MARK: Built-in presets

    func testEveryBuiltInPresetShipsInTheAppAndLoads() throws {
        for preset in BuiltInPreset.allCases {
            let url = try XCTUnwrap(preset.url, "\(preset.rawValue).json is missing from Contents/Resources/Presets")
            let data = try Data(contentsOf: url)
            XCTAssertNotNil(data.barItemDefinitions(), "\(preset.rawValue).json does not decode as a preset")
            let document = PresetDocument(fileURL: url)
            document.load()
            XCTAssertNil(document.loadError, preset.rawValue)
            let items = BarSketch.items(from: data)
            XCTAssertFalse(BarSketch.visibleItems(items).isEmpty, preset.rawValue)
            if let theme = items.first(where: { $0.type == "theme" })?.json["use"]?.stringValue {
                XCTAssertNotNil(ThemeLibrary.factory[theme], "\(preset.rawValue).json uses an unknown theme \(theme)")
            }
            XCTAssertFalse(preset.title.isEmpty)
            XCTAssertFalse(preset.summary.isEmpty)
        }
    }

    /// The enum and the folder must agree: a JSON file without a case would never be offered.
    func testSourceFolderMatchesTheEnum() throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: Self.sourceFolder.path)
            .filter { $0.hasSuffix(".json") }
            .map { String($0.dropLast(5)) }
        XCTAssertEqual(Set(files), Set(BuiltInPreset.allCases.map(\.rawValue)))
    }

    func testBundledCopiesAreTheSourceFiles() throws {
        for preset in BuiltInPreset.allCases {
            let bundled = try Data(contentsOf: try XCTUnwrap(preset.url))
            let source = try Data(contentsOf: Self.sourceFolder.appendingPathComponent(preset.rawValue + ".json"))
            XCTAssertEqual(bundled, source, "\(preset.rawValue).json in the app is stale; rebuild")
        }
    }

    // MARK: Installing with a backup

    func testBackupNameIsDatedToTheMinute() throws {
        XCTAssertEqual(PresetInstaller.backupName(for: target, date: try date(14, 30)), "items.backup-2026-12-19-1430.json")
        XCTAssertEqual(PresetInstaller.backupName(for: target, date: try date(9, 5)), "items.backup-2026-12-19-0905.json")
    }

    func testInstallKeepsTheCurrentFile() throws {
        try Data("[1]".utf8).write(to: target)
        let backup = try XCTUnwrap(try PresetInstaller.install(Data("[2]".utf8), at: target, date: try date(14, 30)))
        XCTAssertEqual(backup.lastPathComponent, "items.backup-2026-12-19-1430.json")
        XCTAssertEqual(try Data(contentsOf: backup), Data("[1]".utf8))
        XCTAssertEqual(try Data(contentsOf: target), Data("[2]".utf8))
    }

    func testSecondInstallInTheSameMinuteNeverOverwritesABackup() throws {
        try Data("[1]".utf8).write(to: target)
        let moment = try date(14, 30)
        try PresetInstaller.install(Data("[2]".utf8), at: target, date: moment)
        let second = try XCTUnwrap(try PresetInstaller.install(Data("[3]".utf8), at: target, date: moment))
        XCTAssertEqual(second.lastPathComponent, "items.backup-2026-12-19-1430-2.json")
        XCTAssertEqual(try backups(), ["items.backup-2026-12-19-1430-2.json", "items.backup-2026-12-19-1430.json"])
        XCTAssertEqual(try Data(contentsOf: directory.appendingPathComponent("items.backup-2026-12-19-1430.json")), Data("[1]".utf8))
        XCTAssertEqual(try Data(contentsOf: second), Data("[2]".utf8))
    }

    func testInstallingTheSameContentChangesNothing() throws {
        try Data("[1]".utf8).write(to: target)
        XCTAssertNil(try PresetInstaller.install(Data("[1]".utf8), at: target, date: try date(14, 30)))
        XCTAssertEqual(try backups(), [])
    }

    func testInstallWithoutAFileCreatesItAndItsFolder() throws {
        let nested = directory.appendingPathComponent("Toque/items.json")
        XCTAssertNil(try PresetInstaller.install(Data("[1]".utf8), at: nested))
        XCTAssertEqual(try Data(contentsOf: nested), Data("[1]".utf8))
    }

    /// AppDelegate watches items.json through an open file descriptor; an atomic replace would orphan it.
    func testInstallRewritesTheFileInPlace() throws {
        try Data("[1]".utf8).write(to: target)
        let before = try FileManager.default.attributesOfItem(atPath: target.path)[.systemFileNumber] as? Int
        try PresetInstaller.install(Data("[2, 3]".utf8), at: target)
        let after = try FileManager.default.attributesOfItem(atPath: target.path)[.systemFileNumber] as? Int
        XCTAssertNotNil(before)
        XCTAssertEqual(before, after)
    }

    // MARK: Sketch

    func testSketchThemeFollowsThePresetAndTheOverride() throws {
        let items = BarSketch.items(from: Data(##"[{"type":"theme","use":"midnight","accentColor":"#FF0000"},{"type":"escape"}]"##.utf8))
        let preset = BarSketchTheme.resolve(items: items, override: nil)
        XCTAssertEqual(preset.pattern, "dots")
        XCTAssertEqual(NSColor(preset.accent).usingColorSpace(.sRGB)?.redComponent ?? 0, 1, accuracy: 0.01)
        XCTAssertEqual(BarSketchTheme.resolve(items: items, override: "paper").pattern, "grid")
        XCTAssertEqual(BarSketch.visibleItems(items).map(\.type), ["escape"])
        XCTAssertEqual(BarSketch.items(from: Data("not json".utf8)).count, 0)
    }
}
