//
//  OnDeviceAI.swift
//  notchX
//
//  Created by dengeX on 29.11.2026.
//

import Foundation
import NaturalLanguage

#if canImport(FoundationModels)
import FoundationModels
#endif

#if canImport(Translation)
import Translation
#endif

enum AIAction: String, CaseIterable, Identifiable {
    case ask, summarize, fixGrammar, rewriteFriendly, rewriteProfessional, shorten, explain, bulletPoints

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ask: return String(localized: "Ask AI")
        case .summarize: return String(localized: "Summarize Clipboard")
        case .fixGrammar: return String(localized: "Fix Spelling and Grammar")
        case .rewriteFriendly: return String(localized: "Make Friendlier")
        case .rewriteProfessional: return String(localized: "Make More Professional")
        case .shorten: return String(localized: "Make Shorter")
        case .explain: return String(localized: "Explain Clipboard")
        case .bulletPoints: return String(localized: "Turn into Bullet Points")
        }
    }

    var keywords: [String] {
        switch self {
        case .ask: return ["ai", "ask", "sor", "yapay zeka"]
        case .summarize: return ["summarize", "özetle", "ozetle", "summary"]
        case .fixGrammar: return ["fix grammar", "grammar", "yazım", "dilbilgisi", "düzelt"]
        case .rewriteFriendly: return ["friendly", "samimi"]
        case .rewriteProfessional: return ["professional", "resmi", "profesyonel"]
        case .shorten: return ["shorter", "kısalt", "kisalt"]
        case .explain: return ["explain", "açıkla", "acikla"]
        case .bulletPoints: return ["bullet", "madde"]
        }
    }

    var symbol: String {
        switch self {
        case .ask: return "sparkles"
        case .summarize: return "text.append"
        case .fixGrammar: return "checkmark.seal"
        case .rewriteFriendly: return "face.smiling"
        case .rewriteProfessional: return "briefcase"
        case .shorten: return "arrow.down.right.and.arrow.up.left"
        case .explain: return "questionmark.bubble"
        case .bulletPoints: return "list.bullet"
        }
    }

    /// Instruction sent with the text. Answers in the text's language.
    var instruction: String {
        switch self {
        case .ask: return "Answer the question helpfully and concisely."
        case .summarize: return "Summarize the following text in a few short sentences."
        case .fixGrammar: return "Fix spelling, grammar and punctuation in the following text. Keep its meaning and tone. Reply with only the corrected text."
        case .rewriteFriendly: return "Rewrite the following text in a warmer, friendlier tone. Reply with only the rewritten text."
        case .rewriteProfessional: return "Rewrite the following text in a clear, professional tone. Reply with only the rewritten text."
        case .shorten: return "Make the following text shorter while keeping the key points. Reply with only the shortened text."
        case .explain: return "Explain the following text simply."
        case .bulletPoints: return "Turn the following text into a short bulleted list. Reply with only the list."
        }
    }
}

@MainActor
enum OnDeviceAI {
    enum AIError: LocalizedError {
        case unavailable(String)
        case empty

        var errorDescription: String? {
            switch self {
            case .unavailable(let reason): return reason
            case .empty: return String(localized: "There's no text to work with. Copy some text first.")
            }
        }
    }

    /// nil when ready; otherwise a user-facing reason.
    static var unavailableReason: String? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return nil
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible:
                    return String(localized: "This Mac doesn't support Apple Intelligence, which notchX uses for private on-device AI.")
                case .appleIntelligenceNotEnabled:
                    return String(localized: "Turn on Apple Intelligence in System Settings to use AI commands.")
                case .modelNotReady:
                    return String(localized: "Apple Intelligence is still downloading. Try again in a little while.")
                @unknown default:
                    return String(localized: "On-device AI isn't available right now.")
                }
            }
        }
        #endif
        return String(localized: "AI commands need macOS 26 or later with Apple Intelligence.")
    }

    static var isAvailable: Bool { unavailableReason == nil }

    /// Runs an action and streams the answer into `onUpdate`.
    static func run(_ action: AIAction, text: String, onUpdate: @escaping @MainActor (String) -> Void) async throws {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { throw AIError.empty }
        if let reason = unavailableReason { throw AIError.unavailable(reason) }
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession(instructions: """
                You are notchX's helpful assistant on the user's Mac. \(action.instruction) \
                Always reply in the same language as the user's text. Use plain text or simple Markdown.
                """)
            let prompt = String(input.prefix(8000))
            let stream = session.streamResponse(to: prompt)
            for try await partial in stream {
                onUpdate(partial.content)
            }
            return
        }
        #endif
        throw AIError.unavailable(unavailableReason ?? "")
    }
}

// MARK: - Translation

@MainActor
enum OnDeviceTranslator {
    /// Translates between the detected language and the target. Turkish ↔ English by default:
    /// Turkish text goes to English, anything else goes to the user's language.
    static func translate(_ text: String, to targetCode: String? = nil) async throws -> (String, String) {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { throw OnDeviceAI.AIError.empty }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(input)
        let sourceCode = recognizer.dominantLanguage?.rawValue ?? "en"
        let userCode = Locale.preferredLanguages.first.map { Locale.Language(identifier: $0).languageCode?.identifier ?? "en" } ?? "en"
        let target = targetCode ?? (sourceCode == userCode ? (userCode == "en" ? "tr" : "en") : userCode)

        #if canImport(Translation)
        if #available(macOS 26.0, *) {
            let source = Locale.Language(identifier: sourceCode)
            let destination = Locale.Language(identifier: target)
            let status = await LanguageAvailability().status(from: source, to: destination)
            switch status {
            case .installed:
                let session = TranslationSession(installedSource: source, target: destination)
                let response = try await session.translate(input)
                return (response.targetText, "\(sourceCode.uppercased()) → \(target.uppercased())")
            case .supported:
                throw OnDeviceAI.AIError.unavailable(String(localized: "Download the \(sourceCode.uppercased()) and \(target.uppercased()) languages in System Settings › General › Language & Region › Translation Languages, then try again."))
            case .unsupported:
                throw OnDeviceAI.AIError.unavailable(String(localized: "Translating from \(sourceCode.uppercased()) to \(target.uppercased()) isn't supported."))
            @unknown default:
                break
            }
        }
        #endif
        throw OnDeviceAI.AIError.unavailable(String(localized: "On-device translation needs macOS 26 or later."))
    }
}
