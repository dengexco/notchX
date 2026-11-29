//
//  Calculator.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Foundation

// MARK: - Calculator

enum Calculator {
    enum CalcError: Error { case invalid }

    /// Evaluates expressions like "2 + 3 * (4 - 1)", "2^10", "sqrt(16)", "15% * 80", "3,5 * 2".
    /// Returns nil for anything that isn't a complete arithmetic expression.
    static func evaluate(_ input: String) -> Double? {
        let trimmed = input.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.count <= 200 else { return nil }
        // Must contain a digit and at least one operator or function, so plain numbers
        // and words don't show up as "calculations".
        guard trimmed.contains(where: \.isNumber) || trimmed.lowercased().contains("pi") else { return nil }
        guard let tokens = tokenize(trimmed), tokens.count > 1 else { return nil }
        var parser = Parser(tokens: tokens)
        guard let value = try? parser.parseExpression(), parser.isAtEnd, value.isFinite else { return nil }
        return value
    }

    /// Formats a result: integers without decimals, others with up to 10 significant digits.
    static func format(_ value: Double) -> String {
        if value == value.rounded(), abs(value) < 1e15 {
            return String(format: "%.0f", value)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumSignificantDigits = 10
        formatter.usesGroupingSeparator = false
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    // MARK: Tokens

    enum Token: Equatable {
        case number(Double)
        case op(Character)
        case lparen, rparen
        case identifier(String)
        case comma
    }

    static func tokenize(_ s: String) -> [Token]? {
        var tokens: [Token] = []
        var chars = Array(s)
        // "3,5" is a decimal comma (Turkish/European) when between digits and no "(" follows a function.
        for i in chars.indices where chars[i] == "," {
            if i > 0, i + 1 < chars.count, chars[i - 1].isNumber, chars[i + 1].isNumber { chars[i] = "." }
        }
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c.isWhitespace { i += 1; continue }
            if c.isNumber || c == "." {
                var j = i
                while j < chars.count, chars[j].isNumber || chars[j] == "." { j += 1 }
                guard let value = Double(String(chars[i..<j])) else { return nil }
                tokens.append(.number(value))
                i = j
                continue
            }
            if c.isLetter {
                var j = i
                while j < chars.count, chars[j].isLetter { j += 1 }
                let word = String(chars[i..<j]).lowercased()
                tokens.append(word == "x" ? .op("*") : .identifier(word))
                i = j
                continue
            }
            switch c {
            case "+", "-", "*", "/", "^", "%": tokens.append(.op(c))
            case "×": tokens.append(.op("*"))
            case "÷": tokens.append(.op("/"))
            case "(": tokens.append(.lparen)
            case ")": tokens.append(.rparen)
            case ",": tokens.append(.comma)
            default: return nil
            }
            i += 1
        }
        return tokens
    }

    // MARK: Parser (recursive descent)

    struct Parser {
        let tokens: [Token]
        var index = 0

        var isAtEnd: Bool { index >= tokens.count }
        private var current: Token? { index < tokens.count ? tokens[index] : nil }

        // expression := term (("+" | "-") term)*
        mutating func parseExpression() throws -> Double {
            var value = try parseTerm()
            while case .op(let o)? = current, o == "+" || o == "-" {
                index += 1
                let rhs = try parseTerm()
                value = o == "+" ? value + rhs : value - rhs
            }
            return value
        }

        // term := power (("*" | "/") power | implicit-multiplication)*
        mutating func parseTerm() throws -> Double {
            var value = try parsePower()
            while true {
                if case .op(let o)? = current, o == "*" || o == "/" {
                    index += 1
                    let rhs = try parsePower()
                    if o == "/" { guard rhs != 0 else { throw CalcError.invalid } }
                    value = o == "*" ? value * rhs : value / rhs
                } else if case .lparen? = current {
                    value *= try parsePower() // 2(3+4)
                } else {
                    return value
                }
            }
        }

        // power := unary ("^" power)?
        mutating func parsePower() throws -> Double {
            let base = try parseUnary()
            if case .op("^")? = current {
                index += 1
                return pow(base, try parsePower())
            }
            return base
        }

        // unary := ("-" | "+") unary | postfix
        mutating func parseUnary() throws -> Double {
            if case .op(let o)? = current, o == "-" || o == "+" {
                index += 1
                let v = try parseUnary()
                return o == "-" ? -v : v
            }
            return try parsePostfix()
        }

        // postfix := primary "%"?
        mutating func parsePostfix() throws -> Double {
            var v = try parsePrimary()
            while case .op("%")? = current {
                index += 1
                v /= 100
            }
            return v
        }

        mutating func parsePrimary() throws -> Double {
            guard let token = current else { throw CalcError.invalid }
            index += 1
            switch token {
            case .number(let v):
                return v
            case .lparen:
                let v = try parseExpression()
                guard case .rparen? = current else { throw CalcError.invalid }
                index += 1
                return v
            case .identifier(let name):
                switch name {
                case "pi", "π": return .pi
                case "e": return M_E
                default: break
                }
                guard case .lparen? = current else { throw CalcError.invalid }
                index += 1
                let arg = try parseExpression()
                guard case .rparen? = current else { throw CalcError.invalid }
                index += 1
                switch name {
                case "sqrt", "karekok": guard arg >= 0 else { throw CalcError.invalid }; return arg.squareRoot()
                case "sin": return sin(arg)
                case "cos": return cos(arg)
                case "tan": return tan(arg)
                case "log": guard arg > 0 else { throw CalcError.invalid }; return log10(arg)
                case "ln": guard arg > 0 else { throw CalcError.invalid }; return log(arg)
                case "abs": return abs(arg)
                case "round": return arg.rounded()
                case "floor": return floor(arg)
                case "ceil": return ceil(arg)
                default: throw CalcError.invalid
                }
            default:
                throw CalcError.invalid
            }
        }
    }
}

// MARK: - Unit conversion

enum UnitConverter {
    struct Result: Equatable {
        let value: Double
        let unitSymbol: String
        let text: String
    }

    /// Converts phrases like "10 km to mi", "100 f in c", "5 kg = lb", "2 gb to mb", "90 dakika to saat".
    static func convert(_ input: String) -> Result? {
        let lower = input.lowercased().replacingOccurrences(of: ",", with: ".")
        let separators = [" to ", " in ", " -> ", " = ", " => ", " kaç ", " ne kadar "]
        guard let sep = separators.first(where: { lower.contains($0) }) else { return nil }
        let parts = lower.components(separatedBy: sep)
        guard parts.count == 2 else { return nil }

        let lhs = parts[0].trimmingCharacters(in: .whitespaces)
        let targetName = parts[1].trimmingCharacters(in: .whitespaces)
        guard let numberEnd = lhs.firstIndex(where: { !($0.isNumber || $0 == "." || $0 == "-") }),
              let value = Double(lhs[..<numberEnd]) else { return nil }
        let sourceName = lhs[numberEnd...].trimmingCharacters(in: .whitespaces)

        guard let source = unit(named: sourceName), let target = unit(named: targetName),
              source.dimension == target.dimension else { return nil }

        let converted = Measurement(value: value, unit: source.unit).converted(to: target.unit).value
        guard converted.isFinite else { return nil }
        return Result(value: converted, unitSymbol: target.unit.symbol,
                      text: "\(Calculator.format(converted)) \(target.unit.symbol)")
    }

    private struct Known {
        let unit: Dimension
        let dimension: String
    }

    private static func unit(named raw: String) -> Known? {
        let name = raw.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        return table[name]
    }

    private static let table: [String: Known] = {
        var t: [String: Known] = [:]
        func add(_ unit: Dimension, _ dim: String, _ names: [String]) {
            for n in names { t[n] = Known(unit: unit, dimension: dim) }
        }
        // Length
        add(UnitLength.kilometers, "length", ["km", "kilometer", "kilometers", "kilometre", "kilometre", "kilometreler"])
        add(UnitLength.meters, "length", ["m", "meter", "meters", "metre"])
        add(UnitLength.centimeters, "length", ["cm", "centimeter", "centimeters", "santim", "santimetre"])
        add(UnitLength.millimeters, "length", ["mm", "millimeter", "millimeters", "milimetre"])
        add(UnitLength.miles, "length", ["mi", "mile", "miles", "mil"])
        add(UnitLength.feet, "length", ["ft", "foot", "feet", "fit"])
        add(UnitLength.inches, "length", ["in", "inch", "inches", "inç", "inc"])
        add(UnitLength.yards, "length", ["yd", "yard", "yards"])
        // Mass
        add(UnitMass.kilograms, "mass", ["kg", "kilogram", "kilograms", "kilo"])
        add(UnitMass.grams, "mass", ["g", "gram", "grams"])
        add(UnitMass.pounds, "mass", ["lb", "lbs", "pound", "pounds", "libre"])
        add(UnitMass.ounces, "mass", ["oz", "ounce", "ounces", "ons"])
        add(UnitMass.metricTons, "mass", ["t", "ton", "tons", "tonne"])
        // Temperature
        add(UnitTemperature.celsius, "temp", ["c", "°c", "celsius", "santigrat", "derece"])
        add(UnitTemperature.fahrenheit, "temp", ["f", "°f", "fahrenheit"])
        add(UnitTemperature.kelvin, "temp", ["k", "kelvin"])
        // Volume
        add(UnitVolume.liters, "volume", ["l", "liter", "liters", "litre"])
        add(UnitVolume.milliliters, "volume", ["ml", "milliliter", "milliliters", "mililitre"])
        add(UnitVolume.gallons, "volume", ["gal", "gallon", "gallons", "galon"])
        add(UnitVolume.cups, "volume", ["cup", "cups", "bardak"])
        // Speed
        add(UnitSpeed.kilometersPerHour, "speed", ["kmh", "km/h", "kph"])
        add(UnitSpeed.milesPerHour, "speed", ["mph"])
        add(UnitSpeed.metersPerSecond, "speed", ["m/s", "mps"])
        add(UnitSpeed.knots, "speed", ["kn", "knot", "knots", "knot"])
        // Data
        add(UnitInformationStorage.bytes, "data", ["b", "byte", "bytes"])
        add(UnitInformationStorage.kilobytes, "data", ["kb", "kilobyte", "kilobytes"])
        add(UnitInformationStorage.megabytes, "data", ["mb", "megabyte", "megabytes"])
        add(UnitInformationStorage.gigabytes, "data", ["gb", "gigabyte", "gigabytes"])
        add(UnitInformationStorage.terabytes, "data", ["tb", "terabyte", "terabytes"])
        // Time
        add(UnitDuration.seconds, "time", ["s", "sec", "secs", "second", "seconds", "saniye"])
        add(UnitDuration.minutes, "time", ["min", "mins", "minute", "minutes", "dk", "dakika"])
        add(UnitDuration.hours, "time", ["h", "hr", "hrs", "hour", "hours", "saat", "sa"])
        return t
    }()
}
