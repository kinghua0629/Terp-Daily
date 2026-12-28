import Foundation
import SwiftData

@Model
final class Article {
    @Attribute(.unique) var id: String
    var sourceID: String
    var sourceName: String
    var categoryRaw: String
    var title: String
    var linkString: String?
    var imageURL: URL?
    var published: Date
    var firstSeen: Date
    var eventStart: Date?
    var eventEnd: Date?
    var location: String?

    /// Short description from the feed (or og:description), plain text.
    var rawSummary: String
    /// The story's text (see StoryText). Also the input for summarization.
    var content: String?
    /// False while the article page may still have more or cleaner text than `content`.
    var fullTextChecked: Bool = false

    var aiHeadline: String?
    var aiSummary: String?
    var aiKeyPoints: [String] = []
    var aiLanguage: String?
    var summaryAttempts: Int = 0

    /// On-device translation of the original title/summary (see TranslationSupport).
    var translatedTitle: String?
    var translatedSummary: String?
    var translatedContent: String?
    var translationLanguage: String?

    /// True when the feed had no date and `published` is just the first-seen time.
    var dateIsEstimated: Bool = false
    var enriched: Bool = false
    var isRead: Bool = false
    var isSaved: Bool = false
    var hasFreeFood: Bool = false
    var isCancelled: Bool = false
    /// The organizer gave a date without a time.
    var isAllDay: Bool = false
    var notified: Bool = false

    init(item: FetchedItem, source: FeedSource, now: Date = .now) {
        id = item.articleID
        sourceID = source.id
        sourceName = source.name
        categoryRaw = source.category.rawValue
        title = item.title
        linkString = item.link?.absoluteString
        imageURL = item.imageURL
        published = min(item.published ?? now, now)
        dateIsEstimated = item.published == nil && item.eventStart == nil
        firstSeen = now
        eventStart = item.eventStart
        eventEnd = item.eventEnd
        location = item.location
        hasFreeFood = item.hasFreeFood
        isAllDay = item.isAllDay
        rawSummary = item.summary
        content = item.content
        if let content = item.content {
            fullTextChecked = content.count >= Self.fullTextLength && !StoryText.looksCutOff(content)
        }
    }

    enum EventChange { case cancelled, updated }

    /// Applies the organizer's edits. Returns what changed if it affects attending: time, place or cancellation.
    @discardableResult
    func updateEvent(from item: FetchedItem) -> EventChange? {
        guard item.articleID == id, eventStart != nil else { return nil }
        let wasCancelled = isCancelled
        if isCancelled != item.isCancelled { isCancelled = item.isCancelled }
        if item.isCancelled { return wasCancelled ? nil : .cancelled }
        guard item.eventStart != nil else { return nil }
        let changed = wasCancelled || eventStart != item.eventStart || eventEnd != item.eventEnd
            || location != item.location
        if title != item.title || rawSummary != item.summary || content != item.content
            || eventStart != item.eventStart || eventEnd != item.eventEnd || location != item.location {
            title = item.title
            rawSummary = item.summary
            content = item.content
            eventStart = item.eventStart
            eventEnd = item.eventEnd
            location = item.location
            aiHeadline = nil
            aiSummary = nil
            aiKeyPoints = []
            aiLanguage = nil
            summaryAttempts = 0
            clearTranslation()
        }
        if link != item.link { linkString = item.link?.absoluteString }
        if hasFreeFood != item.hasFreeFood { hasFreeFood = item.hasFreeFood }
        if isAllDay != item.isAllDay { isAllDay = item.isAllDay }
        return changed ? .updated : nil
    }

    func scheduleStatus(in schedule: Schedule?) -> Schedule.Status {
        guard let eventStart, !isAllDay, let schedule else { return .unknown }
        return schedule.status(start: eventStart, end: eventEnd, url: link)
    }

    /// Start time and place on one line, for notifications.
    var eventDetails: String {
        [eventStart?.formatted(eventTimeFormat), location].compactMap { $0 }.joined(separator: " · ")
    }

    var eventTimeFormat: Date.FormatStyle {
        let day = Date.FormatStyle.dateTime.weekday(.abbreviated).month().day()
        guard isAllDay else { return day.hour().minute().onCampus }
        // An all-day date is midnight on campus, which is the day before farther west.
        return day.onCampus
    }

    var category: FeedCategory { FeedCategory(rawValue: categoryRaw) ?? .news }
    var link: URL? { linkString.flatMap(URL.init(string:)) }
    var hasAISummary: Bool { aiSummary != nil }
    /// Safety alerts are shown word for word and never rewritten by AI.
    var isSafetyAlert: Bool { sourceID == CampusFeeds.alertsID }

    /// Listed with events, but not something to walk over to.
    var isAwayGame: Bool { sourceID == CampusFeeds.awayGamesID }

    /// Summary shown when no AI summary exists.
    var fallbackSummary: String {
        if !rawSummary.isEmpty { return rawSummary }
        if let content, !content.isEmpty { return StoryText.teaser(content, length: 400) }
        return ""
    }

    var displaySummary: String { aiSummary ?? fallbackSummary }

    /// True if a translation exists for the given language key.
    func hasTranslation(for languageKey: String) -> Bool {
        translationLanguage == languageKey && translatedTitle != nil
    }

    /// Title for lists: the translation into the current system language when there is one.
    var listTitle: String {
        guard !AppSettings.prefersOriginalTitles, hasTranslation(for: TranslationSupport.targetKey) else { return title }
        return translatedTitle ?? title
    }

    // MARK: - Full text

    private static let fullTextLength = 600

    /// The story to read in the app. Nil when there is nothing beyond the summary.
    var fullText: String? {
        guard eventStart == nil, !isSafetyAlert, let content,
              content.count >= 200, content.count > rawSummary.count else { return nil }
        return content
    }

    /// Whether opening the story should first look at its page.
    var needsFullText: Bool { !fullTextChecked && eventStart == nil && !isSafetyAlert && link != nil }

    // MARK: - Translation

    private static let titleKey = "title", summaryKey = "summary", bodyKey = "body."

    /// What a translation into the language still lacks, by the key `apply(translations:)` expects.
    func untranslated(for language: String) -> [(key: String, text: String)] {
        let current = translationLanguage == language
        var texts: [(key: String, text: String)] = []
        if !current || translatedTitle == nil { texts.append((Self.titleKey, title)) }
        if !current || translatedSummary == nil, !fallbackSummary.isEmpty {
            texts.append((Self.summaryKey, fallbackSummary))
        }
        if !current || translatedContent == nil, let fullText {
            texts += StoryText.blocks(fullText).enumerated().map { (Self.bodyKey + String($0.offset), $0.element.text) }
        }
        return texts
    }

    func apply(translatedTitle: String, language: String) {
        apply(translations: [Self.titleKey: translatedTitle], of: nil, language: language)
    }

    /// Stores translations of any of the texts from `untranslated(for:)`.
    /// - Parameter source: `content` when they were requested. The body is left out if it changed since.
    func apply(translations: [String: String], of source: String?, language: String) {
        if translationLanguage != language {
            clearTranslation()
            translationLanguage = language
        }
        if let title = translations[Self.titleKey] { translatedTitle = title }
        if let summary = translations[Self.summaryKey] { translatedSummary = summary }
        guard let source, source == content, translations.keys.contains(where: { $0.hasPrefix(Self.bodyKey) }) else { return }
        translatedContent = StoryText.join(StoryText.blocks(source).enumerated().map { index, block in
            var block = block
            if let text = translations[Self.bodyKey + String(index)] {
                block.text = text.split(whereSeparator: \.isNewline).joined(separator: " ")
            }
            return block
        })
    }

    private func clearTranslation() {
        translatedTitle = nil
        translatedSummary = nil
        translatedContent = nil
        translationLanguage = nil
    }

    var textForSummary: String {
        if let content, content.count > rawSummary.count { return content }
        return rawSummary
    }

    /// Whether fetching the article page would add useful text or a photo.
    var needsPageFetch: Bool {
        guard category != .events, link != nil else { return false }
        return imageURL == nil || (content?.count ?? 0) < 600 || rawSummary.isEmpty || titleLooksTruncated
    }

    /// Fetches the article page if it would add something. `enriched` stays false after a temporary
    /// failure so a later refresh tries again. Stays on the caller's actor, which owns the model context.
    func enrich(isolation: isolated (any Actor)? = #isolation) async {
        guard needsPageFetch, let url = link else {
            enriched = true
            return
        }
        finishEnrichment(await ArticleTextExtractor.load(url))
    }

    func finishEnrichment(_ result: ArticlePageResult, now: Date = .now) {
        switch result {
        case .page(let page):
            apply(page: page)
            enriched = true
            fullTextChecked = true
        case .unavailable:
            enriched = true
            fullTextChecked = true
        case .retryLater:
            // Give up after a day so a dead site can't hold up newer stories.
            enriched = now.timeIntervalSince(firstSeen) > 86_400
        }
    }

    /// Fills in a date the listing provides for a story stored without one.
    func applyListingDate(_ date: Date?, now: Date = .now) {
        guard dateIsEstimated, let date else { return }
        published = min(date, now)
        dateIsEstimated = false
    }

    /// How far the story or event is from `now`. Orders lists that mix past news with coming events.
    func distance(from now: Date) -> TimeInterval {
        abs((eventStart ?? published).timeIntervalSince(now))
    }

    private var titleLooksTruncated: Bool { title.hasSuffix("...") || title.hasSuffix("…") }

    func apply(page: ArticlePage) {
        if let image = page.imageURL { imageURL = image }
        // The text around a story can make a rough copy longer than the story itself.
        let length = content?.count ?? 0
        if page.body.count > length || (page.isWholeStory && page.body.count * 2 > length), page.body != content {
            content = page.body
            translatedContent = nil
        }
        if rawSummary.isEmpty, let description = page.description, !description.isEmpty {
            rawSummary = description
            translatedSummary = nil
        }
        if dateIsEstimated, let date = page.published, date <= .now {
            published = date
            dateIsEstimated = false
        }
        if titleLooksTruncated, let pageTitle = page.title, !pageTitle.isEmpty {
            title = pageTitle
            translatedTitle = nil
        }
    }

    func apply(summary: NewsSummary, language: String) {
        aiHeadline = summary.headline
        aiSummary = summary.summary
        aiKeyPoints = summary.keyPoints
        aiLanguage = language
    }
}

extension Date.FormatStyle {
    var onCampus: Date.FormatStyle {
        var style = self
        style.timeZone = ICalParser.defaultTimeZone
        return style
    }
}
