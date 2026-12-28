---
type: synthesis
tags: [backlog, bugs, ideas]
updated: 2026-12-28
sources: [raw/2026-12-25-event-planning.md, raw/2026-12-25-bug-fix-request.md, raw/2026-12-26-feature-ideas-probe.md, raw/2026-12-26-next-ideas-probe.md, raw/2026-12-27-remaining-goals-request.md, raw/2026-12-28-next-features.md, raw/2026-12-28-academic-planning.md]
---
# Improvement backlog

Review of the working tree on 2026-12-25, checked against live feeds and an iOS 27.3 simulator.

## Fixed on 2026-12-25
Requested in `raw/2026-12-25-bug-fix-request.md`. Each has a test in `UMDEventsTests/RegressionTests.swift`.
1. Stories older than 60 days came back as new and unread while their feed still listed them → [[refresh-pipeline]].
2. Two navigation bars for Sports and Departments → [[bottom-tab-navigation]].
3. All-day calendar entries conflicted with the whole day → [[event-planning]].
4. Disabled sources stayed visible → [[ui]].
5. Cancelled summaries and offline page downloads counted as permanent failures → [[summarizer]], [[refresh-pipeline]].
6. Undated Clark School stories stuck to the top → [[umd-engineering]].
7. Events in All sorted by download time → [[ui]].

## Updated on 2026-12-28
- [[academic-planning]] adds Weekly Schedule, Term Progress and GPA Calculator. [[class-schedule]] now previews additions and replacements, with explicit handling of exam settings.
- Timed events use Maryland time across the app and widget. [[adding-a-source]] requires HTTPS and upgrades existing HTTP subscriptions in place.

## Added on 2026-12-27
- [[daily-brief]], [[spotlight]], [[registrar-dates]] for later terms.
- Next Class widget and Control Center button ([[event-planning]]), summer terms and course GPA ([[class-schedule]]), library hours ([[campus-map]]), away games ([[terps-home-games]]).

## Added on 2026-12-26
- [[full-story]], its translation, and translating list titles in one go ([[translation]]).
- [[today]], class change check and exam corrections ([[class-schedule]]), widget choices ([[event-planning]]), event posters ([[story-images]]), all from [[beta-3-ideas]].
- [[registration-deadlines]] for Spring 2027.
- [[siri]], and final exam times with reminders ([[class-schedule]]).

## Added on 2026-12-25
- [[story-images]] and [[campus-map]].
- [[class-schedule]], [[terps-home-games]] and [[umd-alerts]]. Date-only events no longer show as midnight.
- 60-day event window ([[terplink-events]]), saved-event reminders and change alerts ([[event-planning]]).

## Next
The original data-backed features are built. [Issue 8](https://github.com/kinghua0629/Terp-Daily/issues/8) now also lists one-to-one chat. See [[next-feature-options]] for the architecture question and the remaining proposals.

Still to check on an iPhone are the text of the [[daily-brief]], summaries, translation, Siri by voice, notifications and background refresh ([[testing-and-debugging]]).

## Blocked
- Dining hall menus: the menu site didn't respond on 2026-12-26 or 2026-12-27. Try again on another network and during the semester.
- Live Shuttle-UM buses: umd.io's live data no longer works (checked again on 2026-12-27), and no public replacement was found.
- iPad and Mac: a Mac Catalyst build compiles with two project settings, but the user decided on 2026-12-25 not to do it for now.
