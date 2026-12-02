import XCTest
@testable import Taffy

final class TabProviderParseTests: XCTestCase {
    private let chrome = Browser.all.first { $0.kind == .chromium }!
    private let ghostty = Browser.all.first { $0.kind == .ghostty }!

    func testEmptyOutput() throws {
        XCTAssertEqual(try TabProvider.parse("", browser: chrome), [])
    }

    func testBrowserWindows() throws {
        let json = """
        [{"id":"10","active":2,"titles":["A","B"],"urls":["https://a/","https://b/"],"ids":["7",""]},
         {"id":"11","active":0,"titles":["C"],"urls":["https://c/"],"ids":[]}]
        """
        let tabs = try TabProvider.parse(json, browser: chrome)
        XCTAssertEqual(tabs.map(\.title), ["A", "B", "C"])
        XCTAssertEqual(tabs.map(\.windowNumber), [1, 1, 2])
        XCTAssertEqual(tabs.map(\.tabIndex), [1, 2, 1])
        XCTAssertEqual(tabs.map(\.tabID), ["7", nil, nil], "empty or missing ids become nil")
        XCTAssertEqual(tabs.map(\.isActive), [false, true, false])
        XCTAssertEqual(tabs.map(\.ttys), [[], [], []])
    }

    func testMismatchedListsAreTruncated() throws {
        let json = #"[{"id":"1","active":1,"titles":["A","B"],"urls":["https://a/"],"ids":[]}]"#
        XCTAssertEqual(try TabProvider.parse(json, browser: chrome).map(\.title), ["A"])
    }

    func testTerminalTTYsAreShortened() throws {
        let json = """
        [{"id":"w","active":1,"titles":["zsh","vim"],"urls":["~","~/src"],"ids":["t1","t2"],
          "ttys":[["/dev/ttys001","/dev/ttys002"],[""]]}]
        """
        let tabs = try TabProvider.parse(json, browser: ghostty)
        XCTAssertEqual(tabs.map(\.ttys), [["ttys001", "ttys002"], []])
    }

    func testInvalidJSONThrows() {
        XCTAssertThrowsError(try TabProvider.parse("not json", browser: chrome))
    }
}
