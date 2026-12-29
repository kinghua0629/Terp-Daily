import Foundation

/// A saved query and filter set that recomputes matches on open and can alert on new refresh matches.
struct SavedSearch: Codable, Equatable, Identifiable, Sendable {
    var id: String = UUID().uuidString
    var name: String
    var query: String
    var filters: FeedFilters
    /// Nil for global search across all categories.
    var scope: FeedCategory?
    /// Opt-in alert for newly discovered matches on refresh.
    var alertsEnabled: Bool = false
    /// Matches already known when saved or seen on earlier refreshes, preventing initial backlog spam.
    var seenArticleIDs: Set<String> = []

    func matches(
        _ article: Article, now: Date = .now, schedule: Schedule? = nil, disabledSourceIDs: Set<String> = []
    ) -> Bool {
        if let scope, article.category != scope { return false }
        return filters.matches(
            article, searchText: query, now: now, schedule: schedule, disabledSourceIDs: disabledSourceIDs)
    }

    func matchIDs(
        in articles: [Article], now: Date = .now, schedule: Schedule? = nil, disabledSourceIDs: Set<String> = []
    ) -> Set<String> {
        Set(
            articles.filter { matches($0, now: now, schedule: schedule, disabledSourceIDs: disabledSourceIDs) }
                .map(\.id))
    }

    /// Concise summary of the query and active filters for list subtitles.
    var filterSummary: String {
        var parts: [String] = []
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { parts.append("“\(trimmed)”") }
        if let scope {
            parts.append(String(localized: scope.title))
        } else if !filters.category.isEmpty, let category = FeedCategory(rawValue: filters.category) {
            parts.append(String(localized: category.title))
        }
        if filters.freeFoodOnly { parts.append(String(localized: "Free Food")) }
        if filters.fitsSchedule { parts.append(String(localized: "Fits My Schedule")) }
        if filters.savedOnly { parts.append(String(localized: "Saved Only")) }
        if !filters.source.isEmpty { parts.append(filters.source) }
        switch filters.readState {
        case .all: break
        case .unread: parts.append(String(localized: "Unread"))
        case .read: parts.append(String(localized: "Read"))
        }
        switch filters.period {
        case .any: break
        case .today: parts.append(String(localized: "Today"))
        case .tomorrow: parts.append(String(localized: "Tomorrow"))
        case .weekend: parts.append(String(localized: "This Weekend"))
        case .week: parts.append(String(localized: "Past 7 Days"))
        case .month: parts.append(String(localized: "Past 30 Days"))
        case .upcoming: parts.append(String(localized: "Upcoming Events"))
        }
        return parts.joined(separator: " · ")
    }

    static func suggestedName(query: String, filters: FeedFilters, scope: FeedCategory?) -> String {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        var labels: [String] = []
        if filters.freeFoodOnly { labels.append(String(localized: "Free Food")) }
        if filters.fitsSchedule { labels.append(String(localized: "Fits My Schedule")) }
        if filters.savedOnly { labels.append(String(localized: "Saved Only")) }
        if !filters.source.isEmpty { labels.append(filters.source) }
        if let scope {
            labels.append(String(localized: scope.title))
        } else if !filters.category.isEmpty, let category = FeedCategory(rawValue: filters.category) {
            labels.append(String(localized: category.title))
        }
        if labels.isEmpty { return String(localized: "Saved Search") }
        return labels.prefix(2).joined(separator: " · ")
    }
}

/// Evaluates saved searches during refresh with backlog suppression, preference checks and deduplication.
enum SavedSearchMatcher {
    struct Evaluation: Sendable {
        var updatedSearches: [SavedSearch]
        var notifications: [NotificationItem]
        /// Articles claimed by saved-search alerts so the regular digest will not notify twice.
        var alertedArticleIDs: Set<String>
    }

    static func evaluate(
        searches: [SavedSearch],
        articles: [Article],
        initialBacklogIDs: Set<String>,
        notifySavedSearches: Bool,
        disabledSourceIDs: Set<String>,
        schedule: Schedule?,
        now: Date = .now
    ) -> Evaluation {
        guard !searches.isEmpty else {
            return Evaluation(updatedSearches: [], notifications: [], alertedArticleIDs: [])
        }
        let currentIDs = Set(articles.map(\.id))
        let articlesByID = Dictionary(uniqueKeysWithValues: articles.map { ($0.id, $0) })
        var updatedSearches: [SavedSearch] = []
        var matchedSearchNames: [String: [String]] = [:]

        for var search in searches {
            let previousSeen = search.seenArticleIDs
            let matches = articles.filter {
                search.matches($0, now: now, schedule: schedule, disabledSourceIDs: disabledSourceIDs)
            }
            let matchedIDs = Set(matches.map(\.id))
            // Keep seen IDs current and prune deleted articles so UserDefaults stays small.
            search.seenArticleIDs = previousSeen.intersection(currentIDs).union(matchedIDs)
            updatedSearches.append(search)

            guard search.alertsEnabled, notifySavedSearches else { continue }
            for article in matches {
                guard !previousSeen.contains(article.id),
                    !initialBacklogIDs.contains(article.id),
                    !article.isCancelled,
                    !article.isSafetyAlert
                else { continue }
                matchedSearchNames[article.id, default: []].append(search.name)
            }
        }

        let alertedIDs = Set(matchedSearchNames.keys)
        let sortedMatches = alertedIDs.compactMap { articlesByID[$0] }.sorted {
            ($0.eventStart ?? $0.published, $0.id) > ($1.eventStart ?? $1.published, $1.id)
        }
        let notifications = sortedMatches.map { article in
            let names = matchedSearchNames[article.id] ?? []
            let label = names.joined(separator: ", ")
            let body = article.eventStart != nil ? article.eventDetails : article.displaySummary
            return NotificationItem(
                id: article.id,
                title: article.title,
                body: body,
                source: String(localized: "Saved Search: \(label)"))
        }
        return Evaluation(
            updatedSearches: updatedSearches,
            notifications: notifications,
            alertedArticleIDs: alertedIDs)
    }

    /// Merges background refresh seen-ID updates into the current user list without overwriting concurrent edits.
    static func mergeSeenIDs(current: [SavedSearch], evaluated: [SavedSearch]) -> [SavedSearch] {
        let byID = Dictionary(uniqueKeysWithValues: evaluated.map { ($0.id, $0.seenArticleIDs) })
        return current.map { search in
            guard let updated = byID[search.id] else { return search }
            var copy = search
            copy.seenArticleIDs = updated
            return copy
        }
    }
}
