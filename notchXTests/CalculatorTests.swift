//
//  CalculatorTests.swift
//  notchXTests
//
//  Created by dengeX on 29.11.2026.
//

import XCTest
@testable import notchX

final class CalculatorTests: XCTestCase {
    func testBasicArithmeticAndPrecedence() {
        XCTAssertEqual(Calculator.evaluate("2 + 3 * 4"), 14)
        XCTAssertEqual(Calculator.evaluate("(2 + 3) * 4"), 20)
        XCTAssertEqual(Calculator.evaluate("10 / 4"), 2.5)
        XCTAssertEqual(Calculator.evaluate("2^10"), 1024)
        XCTAssertEqual(Calculator.evaluate("2^3^2"), 512, "power is right-associative")
        XCTAssertEqual(Calculator.evaluate("-3 + 5"), 2)
    }

    func testFriendlyInput() {
        XCTAssertEqual(Calculator.evaluate("3,5 * 2"), 7, "decimal comma")
        XCTAssertEqual(Calculator.evaluate("3 x 4"), 12)
        XCTAssertEqual(Calculator.evaluate("8 ÷ 2"), 4)
        XCTAssertEqual(Calculator.evaluate("2(3+4)"), 14, "implicit multiplication")
        XCTAssertEqual(Calculator.evaluate("50% * 80"), 40)
    }

    func testFunctionsAndConstants() throws {
        XCTAssertEqual(Calculator.evaluate("sqrt(16)"), 4)
        XCTAssertEqual(Calculator.evaluate("abs(-7) + 1"), 8)
        XCTAssertEqual(try XCTUnwrap(Calculator.evaluate("2 * pi")), 2 * .pi, accuracy: 1e-12)
    }

    func testRejectsNonExpressions() {
        XCTAssertNil(Calculator.evaluate(""))
        XCTAssertNil(Calculator.evaluate("hello world"))
        XCTAssertNil(Calculator.evaluate("42"), "a plain number isn't a calculation")
        XCTAssertNil(Calculator.evaluate("1 / 0"))
        XCTAssertNil(Calculator.evaluate("2 +"))
        XCTAssertNil(Calculator.evaluate("(1 + 2"))
        XCTAssertNil(Calculator.evaluate("sqrt(-1)"))
        XCTAssertNil(Calculator.evaluate("rm -rf"))
    }

    func testFormatting() {
        XCTAssertEqual(Calculator.format(84), "84")
        XCTAssertEqual(Calculator.format(2.5), "2.5")
        XCTAssertEqual(Calculator.format(1.0 / 3.0), "0.3333333333")
    }
}

final class UnitConverterTests: XCTestCase {
    func testLengthAndMass() throws {
        let km = try XCTUnwrap(UnitConverter.convert("10 km to mi"))
        XCTAssertEqual(km.value, 6.2137, accuracy: 0.001)
        let kg = try XCTUnwrap(UnitConverter.convert("5 kg in lb"))
        XCTAssertEqual(kg.value, 11.023, accuracy: 0.01)
    }

    func testTemperature() throws {
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("100 c to f")).value, 212, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("32 f = c")).value, 0, accuracy: 0.0001)
    }

    func testTurkishUnitsAndDecimalComma() throws {
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("90 dakika to saat")).value, 1.5, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("1,5 km to m")).value, 1500, accuracy: 0.0001)
    }

    func testRejectsMismatchedOrUnknownUnits() {
        XCTAssertNil(UnitConverter.convert("10 km to kg"))
        XCTAssertNil(UnitConverter.convert("10 parsecs to km"))
        XCTAssertNil(UnitConverter.convert("convert this"))
    }
}

final class FuzzyMatcherTests: XCTestCase {
    func testRanking() throws {
        let exact = try XCTUnwrap(FuzzyMatcher.score("safari", in: "Safari"))
        let prefix = try XCTUnwrap(FuzzyMatcher.score("saf", in: "Safari"))
        let initials = try XCTUnwrap(FuzzyMatcher.score("vsc", in: "Visual Studio Code"))
        XCTAssertGreaterThan(exact, prefix)
        XCTAssertGreaterThan(prefix, initials)
    }

    func testWordStartsBeatScatteredMatches() throws {
        let starts = try XCTUnwrap(FuzzyMatcher.score("sp", in: "System Preferences"))
        let scattered = try XCTUnwrap(FuzzyMatcher.score("sp", in: "Disk Utility Spare"))
        XCTAssertGreaterThan(starts, scattered)
    }

    func testNoMatch() {
        XCTAssertNil(FuzzyMatcher.score("xyz", in: "Safari"))
        XCTAssertNil(FuzzyMatcher.score("safarix", in: "Safari"))
    }

    func testIgnoresCaseAndTurkishCharacters() {
        XCTAssertNotNil(FuzzyMatcher.score("gorev", in: "Görev Ekle"))
        XCTAssertNotNil(FuzzyMatcher.score("ISIK", in: "ışık"))
    }
}
