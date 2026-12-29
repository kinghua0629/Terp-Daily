---
type: component
tags: [component, swiftdata]
updated: 2026-12-29
sources: [raw/2026-12-28-academic-planning.md, raw/2026-12-29-version-1-4-0-request.md]
---
# Data model

- `FeedSource` / `FeedKind` (`rss`, `ical`, `htmlList(HTMLListRule)`) / `FeedCategory` (`news`, `events`, `sports`,
  `department`): Codable structs in `UMDEvents/Models/FeedSource.swift`. Defaults are in `DefaultSources.swift`; custom
  sources are persisted by `AppSettings` (UserDefaults JSON). Old HTTP subscriptions upgrade to HTTPS on load, preserving IDs, paths, query strings and source preferences. See [[adding-a-source]]. The GPA draft also lives in settings ([[academic-planning]]).
- `Article` (`@Model`, `UMDEvents/Models/Article.swift`), unique `id = "<sourceID>|<guid>"`. Field groups:
  - content: `title`, `linkString`, `rawSummary` (short), `content` (long, summarizer input)
  - time: `published` (clamped to now), `firstSeen`, `dateIsEstimated`, `eventStart/End`, `location`
  - AI: `aiHeadline`, `aiSummary`, `aiKeyPoints`, `aiLanguage`, `summaryAttempts`
  - translation: `translatedTitle`, `translatedSummary`, `translationLanguage` ([[translation]])
  - state: `enriched`, `isRead`, `notified`, `isSaved`, `hasFreeFood`, `isCancelled`
- `categoryRaw` is stored as a String so `#Predicate` can filter on it.
- Helpers: `apply(page:)`, `apply(summary:language:)`, `apply(translatedTitle:summary:language:)`,
  `displaySummary`, `fallbackSummary`, `listTitle`, `needsPageFetch`, `fullText` ([[full-story]]).
- Schema changes so far are additive (lightweight migration). Use a `VersionedSchema` before any rename or removal.
- `AppSettings` (UserDefaults): disabled source IDs, custom sources, notify categories (default news/sports/department),
  refresh interval (default 1 h), `knownSourceIDs`, `eventReminderLead` (seconds, default 1800, 0 = off), `notifySavedChanges` (default on).

- `AppSettings.hasCompletedWelcome` and `interests` persist the first-run setup and preferred categories. Existing installations without these keys see the welcome once; all categories default selected. Preferences affect All only, leaving source enablement and notification choices independent.
- `FeedFilters` combines keyword terms with source/category/read/time constraints; date windows use event start when available and exclude future items, while Upcoming requires a future event start.

The app explicitly keeps SwiftData in its private container. Only the snapshot in [[event-planning]] uses the shared group.

`FeedSource.byteLimit` caps a download. `Article.isAllDay` marks a date without a time; display it with `eventTimeFormat`, which uses campus time so the day doesn't shift farther west. `AppSettings` also stores `classes` ([[class-schedule]]), `notifySafetyAlerts`, `dailyBrief`, `showsDailyBrief`, `campusWeather` ([[daily-brief]]), `liveActivitiesEnabled` (default false), `savedSearches` (`SavedSearch` with `Codable` `FeedFilters`) and `notifySavedSearches` (default true). Optional sources are added to the disabled ones once, tracked by `offeredSourceIDs`; after that the user's choice counts.
