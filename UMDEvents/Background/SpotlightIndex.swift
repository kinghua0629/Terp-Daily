import CoreSpotlight
import CryptoKit
import Foundation
import SwiftData

/// Puts the stories and events on this iPhone into its own search. Nothing leaves the device.
@MainActor
enum SpotlightIndex {
    private static let domain = "articles"

    /// Replaces the index when what it should hold has changed.
    static func update(container: ModelContainer, sources: [FeedSource]) async {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        // A fresh context sees what the background writer committed.
        guard let articles = try? ModelContext(container).fetch(FetchDescriptor<Article>(sortBy: [SortDescriptor(\.id)])) else { return }
        let items = items(for: articles, enabled: Set(sources.map(\.id)))
        let state = fingerprint(items)
        let index = CSSearchableIndex(name: domain)
        do {
            // Kept in the index itself, so an index that iOS or a new iPhone lost is written again.
            guard try await index.fetchLastClientState() != state else { return }
            startBatch(items, in: index)
            try await index.endBatch(withClientState: state)
        } catch {
            print("Could not update Spotlight: \(error)")
        }
    }

    /// Not async: inside a batch, `endBatch` is what reports the result.
    private static func startBatch(_ items: [CSSearchableItem], in index: CSSearchableIndex) {
        index.beginBatch()
        index.deleteSearchableItems(withDomainIdentifiers: [domain], completionHandler: nil)
        index.indexSearchableItems(items, completionHandler: nil)
    }

    /// The same stories the app's own search finds. The identifier is the article ID, which opens it.
    static func items(for articles: [Article], enabled: Set<String>) -> [CSSearchableItem] {
        articles.filter { !$0.isCancelled && ($0.isSaved || enabled.contains($0.sourceID)) }.map { article in
            let details = CSSearchableItemAttributeSet(contentType: .text)
            details.title = article.listTitle
            details.contentDescription = [article.eventStart == nil ? article.sourceName : article.eventDetails, article.displaySummary]
                .filter { !$0.isEmpty }.joined(separator: "\n")
            // Found by its original title too when the list shows a translation.
            details.alternateNames = article.listTitle == article.title ? nil : [article.title]
            details.keywords = [article.sourceName, "UMD"]
            details.contentCreationDate = article.eventStart == nil ? article.published : nil
            details.startDate = article.eventStart
            details.endDate = article.eventEnd
            let item = CSSearchableItem(uniqueIdentifier: article.id, domainIdentifier: domain, attributeSet: details)
            // Past events leave by themselves. Stories stay as long as the app keeps them, not just the default month.
            item.expirationDate = article.isSaved ? .distantFuture
                : article.eventStart.map { EventPlanning.end(start: $0, end: article.eventEnd).addingTimeInterval(article.isAllDay ? 86_400 : 0) }
                    ?? .distantFuture
            return item
        }
    }

    private static func fingerprint(_ items: [CSSearchableItem]) -> Data {
        var hash = SHA256()
        for item in items {
            let details = item.attributeSet
            let parts = [item.uniqueIdentifier, details.title ?? "", details.contentDescription ?? "", "\(item.expirationDate.timeIntervalSince1970)"]
            hash.update(data: Data(parts.joined(separator: "\u{1F}").utf8))
        }
        return Data(hash.finalize())
    }
}
