//
//  LauncherExtrasTests.swift
//  notchXTests
//
//  Created by dengeX on 29.11.2026.
//

import AppKit
import XCTest
@testable import notchX

final class ColorToolsTests: XCTestCase {
    func testParsesHexAndRGB() throws {
        XCTAssertEqual(try XCTUnwrap(ColorTools.parse("#FF8800")).hexString, "#FF8800")
        XCTAssertEqual(try XCTUnwrap(ColorTools.parse("#f80")).hexString, "#FF8800")
        XCTAssertEqual(try XCTUnwrap(ColorTools.parse("ff8800")).hexString, "#FF8800")
        XCTAssertEqual(try XCTUnwrap(ColorTools.parse("rgb(255, 136, 0)")).hexString, "#FF8800")
    }

    func testRejectsNonColors() {
        XCTAssertNil(ColorTools.parse("hello"))
        XCTAssertNil(ColorTools.parse("#GGGGGG"))
        XCTAssertNil(ColorTools.parse("rgb(300, 0, 0)"))
        XCTAssertNil(ColorTools.parse("1234"), "plain numbers aren't colors")
    }

    func testFormats() throws {
        let formats = Dictionary(uniqueKeysWithValues: ColorTools.formats(try XCTUnwrap(ColorTools.parse("#FF0000"))))
        XCTAssertEqual(formats["HEX"], "#FF0000")
        XCTAssertEqual(formats["RGB"], "rgb(255, 0, 0)")
        XCTAssertEqual(formats["HSL"], "hsl(0, 100%, 50%)")
    }
}

final class SnippetTests: XCTestCase {
    func testPlaceholders() {
        let snippet = Snippet(name: "Test", keyword: "t", text: "Copied: {clipboard}")
        XCTAssertEqual(snippet.expanded(clipboard: "hello"), "Copied: hello")
        let dated = Snippet(name: "Date", keyword: "d", text: "{date}")
        let now = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(dated.expanded(now: now, clipboard: ""), now.formatted(date: .abbreviated, time: .omitted))
    }
}

final class EmojiIndexTests: XCTestCase {
    func testFindsEmojiInEnglishAndTurkish() {
        XCTAssertTrue(EmojiIndex.search("rocket").contains { $0.character == "🚀" })
        XCTAssertTrue(EmojiIndex.search("roket").contains { $0.character == "🚀" })
        XCTAssertTrue(EmojiIndex.search("tomato").contains { $0.character == "🍅" })
        XCTAssertTrue(EmojiIndex.search("zzzznotanemoji").isEmpty)
    }
}

@MainActor
final class LauncherSearchTests: XCTestCase {
    func testCalculatorAndColorResults() {
        let groups = LauncherSearch.shared.search("12*(4+3)")
        XCTAssertEqual(groups.first?.section, .calculator)
        XCTAssertEqual(groups.first?.items.first?.title, "84")

        let colors = LauncherSearch.shared.search("#00FF00").first { $0.section == .colors }
        XCTAssertEqual(colors?.items.first?.title, "#00FF00")
    }

    func testCommandKeywordsWithArguments() {
        let task = LauncherSearch.shared.search("görev süt al").flatMap(\.items).first
        XCTAssertEqual(task?.id, "cmd:addTask")
        let windows = LauncherSearch.shared.search("left half").flatMap(\.items)
        XCTAssertTrue(windows.contains { $0.id == "window:left" })
    }

    func testWebSearchIsAlwaysLast() {
        let groups = LauncherSearch.shared.search("something unusual")
        XCTAssertEqual(groups.last?.section, .web)
    }
}
