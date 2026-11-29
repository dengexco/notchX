//
//  FuzzyMatcher.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Foundation

enum FuzzyMatcher {
    /// Returns nil when `query` doesn't match `text`; otherwise a score where higher is better.
    static func score(_ query: String, in text: String) -> Double? {
        let q = Array(normalize(query).filter { !$0.isWhitespace })
        let t = Array(normalize(text))
        guard !q.isEmpty else { return 0 }
        guard q.count <= t.count else { return nil }

        // Exact and prefix matches are always best.
        let normalizedText = String(t)
        let compactQuery = String(q)
        if normalizedText == compactQuery { return 1000 }
        if normalizedText.hasPrefix(compactQuery) { return 900 - Double(t.count - q.count) }

        var score = 0.0
        var qi = 0
        var previousMatch = -2
        var firstMatch = -1

        for (ti, char) in t.enumerated() where qi < q.count {
            guard char == q[qi] else { continue }
            if firstMatch < 0 { firstMatch = ti }
            var gain = 10.0
            if ti == 0 || isBoundary(t[ti - 1], char) { gain += 30 } // word start / camelCase
            if previousMatch == ti - 1 { gain += 20 }                 // consecutive run
            score += gain
            previousMatch = ti
            qi += 1
        }
        guard qi == q.count else { return nil }

        score -= Double(firstMatch) * 1.5          // prefer matches near the start
        score -= Double(t.count - q.count) * 0.3   // prefer shorter titles
        return max(1, score)
    }

    /// Lowercased and stripped of accents ("Ç" → "c", "İ" → "i").
    static func normalize(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "ı", with: "i")
            .lowercased()
    }

    private static func isBoundary(_ previous: Character, _ current: Character) -> Bool {
        previous == " " || previous == "-" || previous == "_" || previous == "." || previous == "/"
    }
}
