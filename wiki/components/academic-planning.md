---
type: component
tags: [schedule, classes, gpa]
updated: 2026-12-29
sources: [raw/2026-12-28-academic-planning.md, raw/2026-12-29-iphone-duo.md, raw/2026-12-29-version-1-4-0-request.md]
---
# Academic planning

More groups four tools under Academic Planning. The existing Settings → Class Schedule opens the same [[class-schedule]] editor. All calculations run locally. See [[next-feature-options]] for the original proposal.

## Weekly Schedule

`UMDEvents/Events/AcademicWeek.swift` builds seven campus days starting Monday. `UMDEvents/Views/WeeklyScheduleView.swift` shows the agenda, a time grid when there are timed entries, and a day selector. Tap a day to focus, tap it again or choose Full Week to restore all days. The date picker jumps to a specific day.

- Classes and corrected finals come directly from the saved sections, even outside the rolling [[event-planning]] window. Standard [[registration-deadlines]] appear above timed entries. A deadline has no busy duration.
- Non-cancelled bookmarks open their details. A missing end gets the existing one-hour estimate. An overnight event appears on both days unless it ends exactly at midnight. The time grid clips it to each day using wall-clock hours. The agenda gives the precise details when bars overlap.
- With prior full access, `CalendarAccess` queries busy entries for just the visible week. An exact URL and start match the saved copy. A bookmark by itself still leaves the time free in [[today]]. Live calendar behavior needs device verification.
- Between consecutive classes or finals on the same campus day (up to 60 minutes apart), `UMDEvents/Events/ClassTransfer.swift` looks up both buildings in [[campus-map]] and estimates walking time with `MKDirections` (`.walking`), caching resolved building pairs in `CampusWalkRouter`. Same-building transfers report zero walk time; transfers where the walk exceeds the gap or leaves under 3 minutes are flagged as tight. When a building is unknown or a route is unavailable, only the gap is shown (flagged when under 15 minutes). Tapping a transfer opens the destination building on the map.

## Term Progress

`TermProgress` divides completed campus days by the inclusive length of the teaching term, including breaks. The morning of the first class day is 0%, and the day after classes end is 100%. Finals stay separate. The next break includes a break already in progress. The next final comes from the selected term's saved courses after corrections, including an exam in progress. An unknown time never creates a countdown.

## GPA Calculator

`UMDEvents/Events/GPAPlan.swift` follows the [Registrar’s grade weights and example](https://www.registrar.umd.edu/grades-records/grades/gpa-calculation). Use only applicable, graded credits. Graduate D grades carry zero points. Repeats and eligibility need manual review. Excluded rows do not count. F counts toward attempted credits. Decimal division is truncated to three places. The cumulative estimate combines previous GPA times previous GPA credits with the new quality points before truncation.

`AppSettings.gpaPlan` keeps a single draft in local UserDefaults, separate from the widget and the historical PlanetTerp average. Import adds missing course names from a term. Enter credits and projected grades by hand. Clearing the draft leaves saved classes intact.

## Resizing the week

With room for a 320-point date panel and a 290-point agenda, the two scroll independently. Short windows and accessibility text use a single list. The weekday strip and [[ui]] time grid scroll horizontally together to keep the day columns aligned. At accessibility sizes the agenda carries the meeting times and the visual grid is hidden. VoiceOver reads the full day and its plan count. Changing the layout retains the selected day.
