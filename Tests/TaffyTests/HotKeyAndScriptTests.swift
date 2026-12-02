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
    private func browser(_ kind: BrowserKind) -> Browser {
        Browser.all.first { $0.kind == kind }!
    }

    /// Ghostty's window ids are text; the other apps' are numbers that have to
    /// be coerced before `window id` finds the window.
    func testWindowIDCoercion() {
        XCTAssertFalse(Scripts.activate(browser(.ghostty)).contains("widText as integer"))
        XCTAssertTrue(Scripts.activate(browser(.chromium)).contains("widText as integer"))
    }

    func testTerminalTabsAreNotClosed() {
        XCTAssertNil(Scripts.close(browser(.ghostty)))
        XCTAssertNil(Scripts.close(browser(.appleTerminal)))
        XCTAssertNotNil(Scripts.close(browser(.chromium)))
    }

    /// Structural checks for every app, including ones that aren't installed
    /// (the compile test below can only cover installed apps).
    func testScriptsAreWellFormed() {
        for browser in Browser.all {
            for script in [Scripts.activate(browser), Scripts.close(browser)].compactMap({ $0 }) {
                XCTAssertTrue(script.hasPrefix("on run argv"), browser.name)
                XCTAssertTrue(script.hasSuffix("end run"), browser.name)
                XCTAssertEqual(script.components(separatedBy: "tell application id").count, 2, browser.name)
                XCTAssertTrue(script.contains("tell application id \"\(browser.bundleID)\""), browser.name)
            }
        }
    }

    /// Compiles the AppleScripts with osacompile. Compiling resolves each
    /// browser's terminology, so this only runs for browsers that are installed.
    func testScriptsCompileForInstalledBrowsers() throws {
        var compiled = 0
        for browser in Browser.all
        where NSWorkspace.shared.urlForApplication(withBundleIdentifier: browser.bundleID) != nil {
            for script in [Scripts.activate(browser), Scripts.close(browser)].compactMap({ $0 }) {
                let out = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString + ".scpt")
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osacompile")
                process.arguments = ["-o", out.path, "-e", script]
                try process.run()
                process.waitUntilExit()
                XCTAssertEqual(process.terminationStatus, 0, "\(browser.name) script failed to compile")
                try? FileManager.default.removeItem(at: out)
                compiled += 1
            }
        }
        if compiled == 0 { throw XCTSkip("no supported app installed") }
    }
}
