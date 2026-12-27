import Foundation
import FoundationModels

/// A few sentences on what's worth knowing today, written on the device. Each one belongs to a story, so it can be checked.
struct DailyBrief: Codable, Equatable, Sendable {
    struct Point: Codable, Equatable, Identifiable, Sendable {
        let articleID: String
        let text: String

        var id: String { articleID }
    }

    /// Campus day, "yyyy-MM-dd".
    let day: String
    let language: String
    let points: [Point]
}

@Generable
struct BriefDraft: Sendable, Equatable {
    @Generable
    struct Point: Sendable, Equatable {
        @Guide(description: "The number of the item this sentence is about")
        var item: Int

        @Guide(description: "One short sentence saying what a student should know about it")
        var sentence: String
    }

    @Guide(description: "The items that matter most to students, most important first, each item once", .maximumCount(5))
    var points: [Point]
}

extension DailyBrief {
    /// What the brief is written from.
    struct Item: Equatable, Sendable {
        let articleID: String
        let text: String
    }

    static let minimumItems = 3

    /// Recent news and today's events. Safety alerts are never rewritten by AI, so they aren't in it.
    @MainActor
    static func items(from articles: [Article], now: Date = .now) -> [Item] {
        let campus = AcademicTerm.campusCalendar
        let news = articles.filter {
            $0.eventStart == nil && !$0.isSafetyAlert && !$0.dateIsEstimated && $0.published <= now
                && now.timeIntervalSince($0.published) < 48 * 3600
        }.sorted { ($0.published, $0.id) > ($1.published, $1.id) }.prefix(8)
        let events = articles.filter { event in
            guard let start = event.eventStart, !event.isCancelled, !event.isAwayGame else { return false }
            return start > now && campus.isDate(start, inSameDayAs: now)
        }.sorted { ($0.eventStart ?? now, $0.id) < ($1.eventStart ?? now, $1.id) }.prefix(5)
        return (Array(news) + Array(events)).map { article in
            let kind = article.eventStart == nil ? "News" : article.hasFreeFood ? "Event today, free food" : "Event today"
            let summary = StoryText.teaser(article.displaySummary, length: 240)
            return Item(articleID: article.id, text: "[\(kind)] \(article.title)" + (summary.isEmpty ? "" : ": \(summary)"))
        }
    }

    /// Keeps only sentences about an item that was really given.
    static func points(from draft: BriefDraft, items: [Item]) -> [Point] {
        var used: Set<Int> = []
        return draft.points.compactMap { point in
            let text = point.sentence.trimmingCharacters(in: .whitespacesAndNewlines)
            guard items.indices.contains(point.item - 1), !text.isEmpty, used.insert(point.item).inserted else { return nil }
            return Point(articleID: items[point.item - 1].articleID, text: text)
        }
    }
}

extension Summarizer {
    func brief(_ items: [DailyBrief.Item]) async throws -> [DailyBrief.Point] {
        let language = Self.languageName(for: Self.outputLocale)
        // Times and places are shown from the event itself, where the model can't get them wrong.
        let instructions = """
        You write a short daily brief of University of Maryland campus news and events for students. \
        Only use facts stated in the numbered items; never invent details, and never combine two items in one sentence. \
        Leave out clock times and places. \
        Always write in \(language), even when the items are written in another language.
        """
        var items = items
        while true {
            let list = items.enumerated().map { "\($0.offset + 1). \($0.element.text)" }.joined(separator: "\n")
            do {
                let draft = try await LanguageModelSession(instructions: instructions)
                    .respond(to: "Write today's brief from these items.\n\n\(list)", generating: BriefDraft.self).content
                return DailyBrief.points(from: draft, items: items)
            } catch let error as LanguageModelSession.GenerationError {
                guard case .exceededContextWindowSize = error, items.count > DailyBrief.minimumItems else { throw error }
                // News comes first, so shortening from both ends would be fairer, but this rarely happens.
                items.removeLast(items.count / 3)
            }
        }
    }
}
