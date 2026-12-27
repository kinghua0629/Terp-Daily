---
type: component
tags: [events, schedule, today, siri]
updated: 2026-12-27
sources: [raw/2026-12-26-beta-3-ideas-request.md]
---
# Today

The top of All answers "what can I do before my next class?". Code: `UMDEvents/Events/TodayPlan.swift` (the logic, shared with [[siri]]) and `UMDEvents/Views/TodaySection.swift`. Proposed in [[beta-3-ideas]].

- **First rows**: what's on now, and the next class, exam, calendar entry or bookmarked event today or tomorrow. Classes and exams with a known room open the [[campus-map]].
- **Suggestions**: up to 3 events that end before the next class, exam or calendar entry, with 10 minutes free on both sides. The buffer isn't an estimate of the walk. With nothing left today, the rest of the campus day counts.
- **Never suggested**: cancelled and date-only events, events without an end time, and events already running, because it can't be known that they fit. Away games ([[terps-home-games]]) aren't on campus.
- **Bookmarks** are shown but don't block time, because saving isn't the same as going. Once added to the calendar they do block, and are listed once.
- **No classes and no calendar access**: simply the next 3 events within a week.
- Days are campus days and gaps are absolute time, so midnight and daylight saving changes hold.
- The section hides when it is empty or while the list is searched or filtered. Events in it are left out of the list below.

The [[daily-brief]] sits below it.

The existing Fits My Schedule filter still accepts short breaks; see [[event-planning]].
