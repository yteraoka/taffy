import AppKit
import Carbon
import XCTest
@testable import Taffy

final class HotKeySpecTests: XCTestCase {
    func testDefault() throws {
        let spec = try XCTUnwrap(HotKeySpec.parse(HotKeySpec.defaultString))
        XCTAssertEqual(spec.keyCode, UInt32(kVK_Space))
        XCTAssertEqual(spec.modifiers, UInt32(cmdKey) | UInt32(shiftKey))
        XCTAssertEqual(spec.display, "⇧⌘Space")
    }

    func testAliasesAndOrder() throws {
        let spec = try XCTUnwrap(HotKeySpec.parse("Alt + Ctrl + T"))
        XCTAssertEqual(spec.modifiers, UInt32(optionKey) | UInt32(controlKey))
        XCTAssertEqual(spec.display, "⌃⌥T")
    }

    func testInvalid() {
        XCTAssertNil(HotKeySpec.parse("space"), "a modifier is required")
        XCTAssertNil(HotKeySpec.parse("cmd+nosuchkey"))
        XCTAssertNil(HotKeySpec.parse("cmd+a+b"), "only one key")
    }
}

final class ScriptsTests: XCTestCase {
    func testGhosttyWindowIDsAreNotCoercedToIntegers() {
        let ghostty = Browser.all.first { $0.kind == .ghostty }!
        XCTAssertFalse(Scripts.activate(ghostty).contains("widText as integer"), "Ghostty window ids are text")
    }

    func testTerminalTabsAreNotClosed() {
        for browser in Browser.all {
            XCTAssertEqual(Scripts.close(browser) == nil, browser.category == .terminal, browser.name)
        }
    }

    func testScriptsTargetTheirOwnApp() {
        for browser in Browser.all {
            for script in [Scripts.activate(browser), Scripts.close(browser)].compactMap({ $0 }) {
                XCTAssertTrue(script.hasPrefix("on run argv"))
                XCTAssertTrue(script.hasSuffix("end run"))
                XCTAssertEqual(script.components(separatedBy: "tell application id").count, 2)
                XCTAssertTrue(script.contains("tell application id \"\(browser.bundleID)\""), browser.name)
            }
        }
    }

    /// JXA resolves terminology at run time, so the fetch scripts compile
    /// (catching syntax errors) without the apps being installed.
    func testFetchScriptsCompile() throws {
        for kind in [BrowserKind.chromium, .safari, .arc, .ghostty, .appleTerminal] {
            XCTAssertEqual(try osacompile(Scripts.fetchTabs(for: kind), javaScript: true), 0,
                           "\(kind) fetch script failed to compile")
        }
    }

    /// Compiling AppleScript resolves each app's terminology, so this only
    /// runs for apps that are installed.
    func testScriptsCompileForInstalledBrowsers() throws {
        var compiled = 0
        for browser in Browser.all
        where NSWorkspace.shared.urlForApplication(withBundleIdentifier: browser.bundleID) != nil {
            for script in [Scripts.activate(browser), Scripts.close(browser)].compactMap({ $0 }) {
                XCTAssertEqual(try osacompile(script), 0, "\(browser.name) script failed to compile")
                compiled += 1
            }
        }
        if compiled == 0 { throw XCTSkip("no supported app installed") }
    }

    /// Runs osacompile on `script` and returns its exit status.
    private func osacompile(_ script: String, javaScript: Bool = false) throws -> Int32 {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".scpt")
        defer { try? FileManager.default.removeItem(at: out) }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osacompile")
        process.arguments = (javaScript ? ["-l", "JavaScript"] : []) + ["-o", out.path, "-e", script]
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }
}
