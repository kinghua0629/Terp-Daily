import Foundation
import Translation

/// On-device translation (Apple Translation framework) of the original English text into
/// the system language. AI summaries are already generated in the system language, so this
/// covers what the AI doesn't rewrite: titles, original summaries and the full story.
enum TranslationSupport {
    /// All built-in UMD sources publish in English.
    static let sourceLanguage = Locale.Language(identifier: "en")

    static var targetLanguage: Locale.Language {
        Locale.Language(identifier: Locale.preferredLanguages.first ?? "en")
    }

    /// Stable key stored with a translation so a later system-language change invalidates it.
    static var targetKey: String { targetLanguage.minimalIdentifier }

    /// Only offer translation when the system language isn't English.
    static var isNeeded: Bool { targetLanguage.languageCode != .english }

    /// False when Apple doesn't support this language pair at all. A pair that is supported
    /// but not downloaded yet still returns true: the system asks the user to download it.
    static func isSupported() async -> Bool {
        let status = await LanguageAvailability().status(from: sourceLanguage, to: targetLanguage)
        return status != .unsupported
    }

    /// Whether to show translation controls.
    static func isOffered() async -> Bool {
        guard isNeeded else { return false }
        #if targetEnvironment(simulator)
        // The Simulator reports every pair as unsupported; show the controls anyway for UI work.
        return true
        #else
        return await isSupported()
        #endif
    }

    static func configuration() -> TranslationSession.Configuration {
        TranslationSession.Configuration(source: sourceLanguage, target: targetLanguage)
    }
}

extension TranslationSession {
    /// Translates texts in one request and returns the results by key.
    func translate(_ texts: [(key: String, text: String)]) async throws -> [String: String] {
        let responses = try await translations(from: texts.map { Request(sourceText: $0.text, clientIdentifier: $0.key) })
        return Dictionary(responses.compactMap { r in r.clientIdentifier.map { ($0, r.targetText) } },
                          uniquingKeysWith: { first, _ in first })
    }
}
