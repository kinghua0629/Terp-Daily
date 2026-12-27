import Foundation

/// Clean-up for built-in feeds that carry more than the app should show.
enum CampusFeeds {
    static let alertsID = "umd-alerts"
    static let gamesID = "umterps-games"
    /// The same calendar as `gamesID`. Off until the user turns it on.
    static let awayGamesID = "umterps-away-games"
    static let eventsID = "terplink-events"
    /// The same events as the calendar, with posters. Dates there are harder to read, so only the pictures are used.
    static let postersURL = URL(string: "https://terplink.umd.edu/events.rss")!

    static func adjust(_ items: [FetchedItem], sourceID: String, now: Date = .now, trackedIDs: Set<String> = []) -> [FetchedItem] {
        switch sourceID {
        case alertsID: items.filter { isCurrentAlert($0, now: now) }.map(withoutLogo)
        case gamesID, awayGamesID:
            items.compactMap { game($0, away: sourceID == awayGamesID, isTracked: trackedIDs.contains($0.articleID)) }
        default: items
        }
    }

    /// Drops the monthly siren test and anything older than stories are kept.
    private static func isCurrentAlert(_ item: FetchedItem, now: Date) -> Bool {
        if item.title.range(of: #"(?i)\balerts? test\b"#, options: .regularExpression) != nil { return false }
        guard let published = item.published else { return true }
        return now.timeIntervalSince(published) < 60 * 86_400
    }

    /// Every alert carries the same banner.
    private static func withoutLogo(_ item: FetchedItem) -> FetchedItem {
        var item = item
        item.imageURL = nil
        return item
    }

    /// The calendar lists every game and radio show. Only home games are campus events; the others have a source of their own.
    private static func game(_ item: FetchedItem, away: Bool, isTracked: Bool) -> FetchedItem? {
        var item = item
        // "[W] Maryland Baseball vs Iowa" once it's over
        item.title = item.title.replacingOccurrences(of: #"^\[[A-Z]\]\s*"#, with: "", options: .regularExpression)
        let isHome = item.location?.hasPrefix("College Park") == true
        // Games without a place could be either, so they are in neither list.
        let isListed = !item.title.contains("Broadcasting") && (away ? !isHome && item.location != nil : isHome)
        // A game that was already listed keeps updating even if it moves.
        guard isListed || isTracked else { return nil }
        if let venue = item.location?.components(separatedBy: "College Park, MD, ").last { item.location = venue }
        if let link = item.link?.absoluteString {
            item.link = URL(string: link.replacingOccurrences(of: "https://admin.umterps.com/", with: "https://umterps.com/"))
        }
        // The first line repeats the title, and the long streaming links are on the event page.
        let details = item.summary.split(separator: "\n").dropFirst().filter { !$0.contains("http") }
            .joined(separator: "\n")
        item.summary = details
        item.content = details.isEmpty ? nil : details
        return item
    }
}
