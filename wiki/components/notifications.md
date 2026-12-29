---
type: component
tags: [component, notifications]
updated: 2026-12-29
sources: [raw/2026-12-29-version-1-4-0-request.md]
---
# Notifications

`UMDEvents/Notifications/Notifier.swift`, local only (`UNNotificationRequest` with a nil trigger).

- **One notification per refresh**: a single new item shows its title, source and summary, with `userInfo["articleID"]`
  for deep linking. Several items become "N new updates" plus the first three titles.
- **Readiness** ([[refresh-pipeline]] step 6): send once the item has an AI summary, OR AI is unavailable, OR it has
  ≥2 failed attempts, OR it's an event, OR it was first seen >6 h ago. Otherwise wait for the next run.
- Disabled categories: items are marked notified anyway, so turning a category on later doesn't dump a backlog.
- Tapping a notification: `AppDelegate` sets `AppEnvironment.pendingArticleID`, and `ContentView` switches to the
  item's category tab (Sports and Departments open inside More) and pushes the article ([[ui]]).
- **Saved events** use their own path and ignore the category switches: reminders with ID `reminder|<articleID>` and organizer changes with ID `change|<articleID>` (a later change replaces the earlier one). Changes are posted before the summarizing step, since background time may run out. See [[event-planning]].
- Foreground presentation: banner, list and sound.
- Permission is requested on first launch (skipped with the DEBUG flag `-skipNotificationPrompt`; see [[testing-and-debugging]]).

## Safety alerts
New [[umd-alerts]] from the last 24 hours are posted one by one before the slow refresh steps, not in the digest. Settings has a separate switch, on by default.

## Final exams
See [[class-schedule]]. IDs are `reminder|exam|<term>|<course>|<seconds before>`. On the first launch none were pending when notifications were allowed; they were scheduled at the next sync (refresh or schedule change).

Exam reminders name the room once the user has entered it ([[class-schedule]]).

## Registration deadlines
See [[registration-deadlines]]. IDs are `reminder|deadline|<day>|<days before>`. They carry `Notifier.deadlinesKey` instead of an article ID.

## Saved search alerts
`UMDEvents/Models/SavedSearch.swift` (`SavedSearchMatcher.evaluate`) checks opt-in saved searches during [[refresh-pipeline]]. Existing matches are seeded into `seenArticleIDs` when a search is saved or its alert switch is turned on. The seed comes from `SavedSearch.matchIDs` over every stored article, not from the list on screen: All hides categories outside the user's interests, but the search still matches them, and first-fetch source backlogs (`initialBacklogIDs`) are excluded. Alerts respect `AppSettings.notifySavedSearches`, disabled sources and cancellations, skip safety alerts, deduplicate an article matched by multiple saved searches into one notification (`search|<articleID>` for a single match or a grouped count), and mark matched articles `notified = true` so the regular category digest will not notify twice.
