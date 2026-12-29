---
type: overview
tags: [overview]
updated: 2026-12-29
sources: [raw/2026-11-02-user-decisions.md, raw/2026-11-02-initial-plan.md, raw/2026-12-28-academic-planning.md, raw/2026-12-29-iphone-duo.md, raw/2026-12-29-iphone-regression.md, raw/2026-12-29-version-1-3-1-request.md, raw/2026-12-29-version-1-4-0-request.md]
---
# Terp Daily — overview

An iOS app that collects University of Maryland news, events, sports and department stories, summarizes them
**on the iPhone** with Apple Intelligence, and pushes **local** notifications. No server.

## Hard constraints (from the user)
- Summaries run on-device (Foundation Models) → [[summarizer]], [[local-only-no-server]].
- Devices without Apple Intelligence still work, showing the feed's own summary → [[summarizer]].
- Language follows the system: localized UI, summaries in the system language, and a Translate button for the
  original English text on non-English systems → [[localization]], [[translation]].
- Navigation lives at the bottom (Liquid Glass tab bar) → [[bottom-tab-navigation]], [[ui]].

## How it works (one paragraph)
[[background-refresh]] (or a pull-to-refresh) runs the [[refresh-pipeline]]: fetch every enabled source in
parallel ([[feed-parsing]]), store new items in SwiftData ([[data-model]]), fetch article pages for undated or photo-less items,
summarize a few with Apple Intelligence, then post one [[notifications|notification]] for what's new.

## Sources
[[maryland-today]] · [[diamondback]] · [[terplink-events]] · [[maryland-athletics]] · [[umd-cs]] · [[umd-engineering]]
· [[umd-alerts]] · [[terps-home-games]]
— and users can add their own RSS/iCal feeds ([[adding-a-source]]).

## Stack
SwiftUI + SwiftData ([[native-swiftui-over-cross-platform]]), iOS 26+, Swift 5 language mode, bundle ID `com.kinghua.UMDEvents` ([[bundle-identifier]]), no third-party dependencies
([[regex-html-instead-of-swiftsoup]]). Xcode project with folder-synchronized groups, so new files in
`UMDEvents/` are picked up automatically.

## Status (2026-12-28)
Version 1.3.0 (build 5) adds [[academic-planning]] in More, including a weekly schedule, section preview, GPA estimates and term progress. See [[class-schedule]] for handling exam settings during a switch.

The app, test bundle and widget compile. All 143 Swift Testing cases pass in the iOS 27.3 simulator. Remaining bugs and ideas: [[improvement-backlog]]. Home Screen widgets, the Control Center button and [[spotlight]] work in the simulator. The Lock Screen widget and live calendar behavior remain unverified for [[event-planning]]. First-run welcome, saved interests, per-section search/filters, and a global Search page are implemented with native tab navigation (see [[ui]]). The six original sources were verified live during initial implementation, [[umd-alerts]] and [[terps-home-games]] on 2026-12-25. Not yet verified on a real device: AI summaries, the [[daily-brief]],
translation, background refresh timing, notification delivery — see [[testing-and-debugging]] and [[gotchas]].

## Version 1.3.1 (build 6)

Version 1.3.1 adds adaptive layouts for [[academic-planning]], the event feed, [[full-story]] and [[campus-map]]. The orientation delegate keeps compact displays in portrait and permits both landscape orientations on expanded displays. See [[testing-and-debugging]] for simulator coverage and pending display transitions.

The adaptive layout changes passed 148 tests on each of the iPhone 17e and iPhone 18 Pro Max simulators. The published 1.3.0 test count above refers to build 5.

## Version 1.4.0 (build 7)

Version 1.4.0 implements all four items in [Issue 18](https://github.com/kinghua0629/Terp-Daily/issues/18):
- Walking time estimates between consecutive classes with known campus buildings in [[academic-planning]], [[class-schedule]] previews and [[today]], falling back to the available gap when a route is unavailable.
- Opt-in class Live Activities on the Lock Screen and Dynamic Island (`Shared/ClassLiveActivity.swift`, `UMDEventsWidget/ClassLiveActivityWidget.swift`, `UMDEvents/Events/ClassLiveActivityManager.swift`) that move to the next class when one ends and are fully updated or ended by the app ([[class-schedule]]).
- Saved searches (`UMDEvents/Models/SavedSearch.swift`, `UMDEvents/Views/SavedSearchesView.swift`) with optional refresh alerts in [[refresh-pipeline]] and [[notifications]], suppressing initial backlogs and deduplicating overlapping matches.
- Personalized Morning Brief (`UMDEvents/AI/MorningBrief.swift`, `UMDEvents/Fetching/CampusWeather.swift`) combining today’s classes, saved events, campus headlines and Open-Meteo weather, remaining usable offline and without Apple Intelligence ([[daily-brief]]).

All 159 Swift Testing cases pass in the iOS 27.3 simulator. Live Activities were checked on the simulator's Lock Screen and Dynamic Island. Their behavior on a real iPhone, background Live Activity updates, and on-device Apple Intelligence brief generation remain device-only checks ([[testing-and-debugging]]).
