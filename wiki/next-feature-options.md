---
type: synthesis
tags: [backlog, schedule, events]
updated: 2026-12-29
sources: [raw/2026-12-28-next-features.md, raw/2026-12-27-remaining-goals-request.md, raw/2026-12-28-academic-planning.md, raw/2026-12-29-version-1-4-0-request.md]
---
# Feature options after 1.2.1

Proposals from reviewing `07cb11d` and [issue 8](https://github.com/kinghua0629/Terp-Daily/issues/8). Section preview and week view are implemented in v1.3.0 ([[academic-planning]]), and saved searches with keyword alerts are implemented in v1.4.0 ([[notifications]], [[ui]]). Event invitations and chat remain for v1.5.0.

## Preview a section change

In `UMDEvents/Views/ClassScheduleView.swift`, picking a new section calls `AppSettings.addClass`. It replaces the old section for that course and term. The classes observer in `UMDEvents/App/AppSettings.swift` drops any [[class-schedule]] exam correction for the removed section. A student comparing sections can lose a confirmed exam room just by trying another one.

Show a read-only comparison before replacing a section. Exclude the outgoing section from the comparison. Expand actual meetings across the term with `Schedule.classBlocks` so breaks and short sessions count. Show the first clash, a tight transfer between buildings, or unknown times. Flag any exam correction that would be lost. Cancel must leave the schedule, corrections, reminders and widget unchanged. Test non-overlapping summer sessions and a change with a confirmed exam.

## Other options using existing data

- **Week view** (medium effort). Open from [[today]]. Combine classes, exams, registration deadlines and saved events by campus day. Keep deadlines separate from busy time and distinguish bookmarks from commitments. Reuse [[event-planning]] calendar access only when available.
- **Event invitations** (small). `UMDEvents/Views/ArticleDetailView.swift` shares a URL. Offer a second action with the event name, campus time, venue, original link and an optional meeting point. Preview before sharing and exclude private schedule details. This covers arranging a meetup. The private inbox requested in issue 8 remains open. Remote chat needs a decision on identity, message delivery and storage under [[local-only-no-server]].
- **Saved searches** (small for a shortcut). Store a query and filters from `UMDEvents/Models/FeedFilters.swift`, such as “career fair” filtered to events that fit. Recompute on opening. If alerts follow, respect [[notifications]] preferences and first-fetch suppression, and deduplicate matches across searches.

## Constraints at review time

Both fixes below are now in [[improvement-backlog]]. At the time of review, timed events used device time in `UMDEvents/Models/Article.swift` and the detail interval, while Today used campus time. Custom feed validation still accepted HTTP. The last recorded dining menu and live bus probes were on December 27. Neither was retried in this review.
