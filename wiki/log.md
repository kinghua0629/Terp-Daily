# Wiki log

Append-only. Each entry starts with `## [YYYY-MM-DD] <op> | <title>` (op: ingest, query, lint, change).
`grep "^## \[" wiki/log.md | tail -5` shows recent activity.

## [2026-11-02] ingest | Initial plan and user decisions
Created [[overview]], [[local-only-no-server]], [[bundle-identifier]] from `raw/2026-11-02-initial-plan.md` and
`raw/2026-11-02-user-decisions.md`.

## [2026-11-02] ingest | Feed probe
Created the six source pages, [[feed-parsing]], [[terplink-instead-of-calendar]], [[regex-html-instead-of-swiftsoup]].

## [2026-11-02] change | First implementation
Documented [[refresh-pipeline]], [[summarizer]], [[data-model]], [[background-refresh]], [[notifications]], [[ui]],
[[localization]]. Logged parsing bugs in [[gotchas]].

## [2026-11-02] query | Cross-platform vs Liquid Glass
Filed the answer as [[native-swiftui-over-cross-platform]].

## [2026-11-02] change | Bottom tab navigation
[[bottom-tab-navigation]]; updated [[ui]].

## [2026-11-02] change | Translate button
Created [[translation]] from the user request and `raw/2026-11-02-simulator-findings.md`; updated [[data-model]],
[[localization]], [[gotchas]].

## [2026-11-02] lint | Initial health check
Ran `tools/wiki_lint.py`; no broken links or orphans.

## [2026-11-02] change | Welcome, interests and search

Added first-run welcome and persisted interests, a bottom global search entry, and independent per-section keyword/source/read/time filters. Global search covers all downloaded categories; All follows interests including events. Added Chinese strings and filter/settings regression tests. See [[ui]] and [[data-model]].

## [2026-11-02] change | Search as the final navigation tab

Moved global search from a bottom button/sheet into the final native Search tab, following the user clarification. Retains filters and a separate navigation stack. See [[ui]] and [[bottom-tab-navigation]].

## [2026-11-02] change | Center search navigation

Centered Search in a custom bottom navigation bar with equally sized category groups. Retained category pages and navigation stacks. See [[ui]] and [[bottom-tab-navigation]].

## [2026-11-02] change | Remove duplicate navigation layer

User reported a second navigation layer after centering Search. Removed the system TabView container while retaining independent navigation stacks in ZStack pages. Only the custom bottom bar remains. See [[ui]] and [[bottom-tab-navigation]].

## [2026-11-02] change | Restore native tab navigation

Removed custom navigation and ZStack switching at the user’s request. Restored native TabView with Search as the third regular tab. System overflow controls compact layouts. See [[ui]] and [[bottom-tab-navigation]].

## [2026-11-02] change | Reconcile wiki for GitHub publication

Rewrote [[bottom-tab-navigation]] around the final native TabView decision; updated [[overview]], [[localization]] and [[testing-and-debugging]] for welcome/preferences, search/filter behavior, test coverage and remaining visual checks.

## [2026-12-25] change | Campus event planning
Added [[event-planning]], Free Food and schedule filters, calendar drafts, bookmarks, map links, same-ID updates and a public-feed widget. Added 11 tests and documented device verification.

## [2026-12-25] query | What to improve or add next
Reviewed the working tree against live feeds and the simulator. Filed bugs and ideas as [[improvement-backlog]]; updated test status in [[overview]] and [[testing-and-debugging]].

## [2026-12-25] change | Fix the seven reviewed bugs
Pruning, retries, listing dates, all-day conflicts, disabled sources, mixed-list order and the double navigation bar. Added 9 regression tests; checked the 60-day case, More navigation and disabled sources in a simulator. See [[improvement-backlog]].

## [2026-12-25] change | Longer event window and saved-event alerts
Events now cover 60 days. Bookmarked events get a reminder and organizer-change notifications. Added 5 tests and saw a reminder arrive in the simulator; change notifications are covered by tests only. See [[event-planning]], [[notifications]], [[terplink-events]].

## [2026-12-25] change | Test the widget and show dates for later events
Checked small and medium widgets in the simulator. Events beyond 6 days now show the date instead of the weekday. See [[event-planning]] and [[testing-and-debugging]].

## [2026-12-25] change | Class schedule, home games and UMD Alerts
Added section lookup with official term dates, home games as events, and safety alerts with their own notifications. Fixed date-only events showing as midnight. 9 new tests. Checked in the simulator with live data: section search, a real class conflict, 32 games, 10 alerts, no backlog notifications. Alert notifications are covered by tests only. See [[class-schedule]], [[terps-home-games]], [[umd-alerts]].

## [2026-12-25] change | Story images and campus map
Lists and story pages show publisher photos, and new stories without one get it from the article page. Added an offline list of 152 campus places with search, filters, class buildings and links from event locations. 7 new tests. Checked in the simulator in English and Chinese; a fresh fetch gave all 27 news stories a photo. Walking directions open Apple Maps, but the route itself wasn't checked. See [[story-images]], [[campus-map]].

## [2026-12-25] change | Calendar app icon
Replaced the UMD wordmark and gold stripe with a red, white and gold calendar design. Verified the installed icon on the iPhone 18 Pro simulator Home Screen. See [[ui]] and `raw/2026-12-25-app-icon-request.md`.

## [2026-12-26] query | What else to add
Probed final exams, deadlines, TerpLink posters, menus, buses and library hours. Reordered the ideas and listed what is blocked in [[improvement-backlog]].

## [2026-12-26] change | Siri and final exam reminders
Added six App Intents with English and Chinese phrases, and exam times for saved classes with overlap warnings and reminders. 13 new tests. Checked in the simulator: two actions run from Shortcuts, a building opened on the map, the exam list in Chinese, and an exam reminder delivered. Speaking to Siri still needs a device. See [[siri]], [[class-schedule]].

## [2026-12-26] query | What to build after Beta 2
Reviewed the schedule, filters, Siri actions and widget snapshot. Proposed recommendations between classes and compared four independent additions in [[beta-3-ideas]].

## [2026-12-26] query | What to add after beta 2
Confirmed that the Spring 2027 registration dates are posted, so deadlines with reminders come first. Menus are still unreachable. See [[improvement-backlog]].

## [2026-12-26] change | Registration deadline reminders
Added the Spring 2027 add, drop, refund and withdrawal dates with a page in More and reminders the user can choose per deadline. 6 new tests. Checked in the simulator in Chinese: the list, the number of scheduled reminders, switching one off, and opening the list from a sample notification. A real deadline reminder firing at 9 a.m. wasn't seen. See [[registration-deadlines]].

## [2026-12-26] change | Beta 3 ideas
Built all five proposals in [[beta-3-ideas]]: the [[today]] section with a Siri action, a check for class changes, exam corrections ([[class-schedule]]), widget choices ([[event-planning]]) and event posters ([[story-images]]). 17 new tests. Checked in the simulator in Chinese with sample events and a sample exam; class changes and posters used live data. Showing free food in the widget and calendar entries in Today were only covered by tests. Not tried on a real iPhone.

## [2026-12-26] change | GitHub Actions
Added a workflow that runs the tests on pull requests and `main`, and adds an unsigned .ipa to published releases ([[ci-and-releases]]). Its test and packaging steps passed on this Mac with Xcode 27.3 from a fresh copy of v1.0.0. Not yet run on GitHub, where it uses Xcode 26.6.

## [2026-12-26] change | Nightly builds
Every push to `main` that passes the tests now updates one `nightly` pre-release ([[ci-and-releases]]). The publish step was only rehearsed with a stand-in for `gh`. The earlier workflow ran on GitHub: all tests pass with Xcode 26.6.

## [2026-12-26] change | Tests required before merging
Added a GitHub ruleset that blocks merging into `main` until the `test` check passes ([[ci-and-releases]]).

## [2026-12-26] change | README screenshots
Added five screenshots to the README at the user's request, taken in the simulator with live events and two real Spring 2027 sections. How to retake them: [[testing-and-debugging]].

## [2026-12-26] change | Whole stories in the app
Stories show their full text below the summary ([[full-story]]). The Translate button now covers that text, and lists can translate all their titles at once ([[translation]]). Article pages give cleaner text than before, with lists and subheadings and without footers. Retook the README screenshots and added one of a sample story. Upgrading was checked with a copy of an older store. Real translation still needs a device.

## [2026-12-26] change | Version 1.1.0
The app and widget are now 1.1.0 (build 2), and `CHANGELOG.md` lists what changed since 1.0.0. How to number a version: [[ci-and-releases]].

## [2026-12-27] change | Remaining goals of issue 8
Built the nine open goals that have a data source: [[daily-brief]], [[registrar-dates]], [[spotlight]], the Next Class widget and Control Center button ([[event-planning]]), summer terms and course GPA ([[class-schedule]]), library hours ([[campus-map]]) and away games ([[terps-home-games]]). Dining menus and live buses still have no working source. 21 new tests. Checked in the simulator with live data: the class search in Spring and Summer 2027, exam times read from the Registrar, the medium Next Class widget, the button opening Registration Deadlines, finding and opening a story from Spotlight, McKeldin's hours, and 50 away games after turning them on. The brief was only seen with sample text, because no model runs here.

## [2026-12-27] change | Version 1.2.0
The app and widget are now 1.2.0 (build 3), and the changelog entry for the features merged on this day has its version. See [[ci-and-releases]].

## [2026-12-27] change | Renamed to Terp Daily
The English name is now Terp Daily instead of UMD Events, everywhere users see it. The GitHub repository is now Terp-Daily. Identifiers and the Chinese name stay. See [[app-name]].

## [2026-12-27] change | Version 1.2.1
The app and widget are now 1.2.1 (build 4), the first version called Terp Daily ([[app-name]]). See [[ci-and-releases]].

## [2026-12-28] query | Feature options after 1.2.1
Compared issue 8 with the app and [[improvement-backlog]]. Recorded four [[next-feature-options]], starting with previewing schedule conflicts and lost exam corrections before switching sections.

## [2026-12-28] change | Academic planning in 1.3.0
Added [[academic-planning]] in More and a preview before changing the [[class-schedule]]. Discarding manual exam settings requires confirmation. Timed events use Maryland time across [[event-planning]] and [[siri]]. Old HTTP subscriptions upgrade to HTTPS with the same IDs. App and widget are 1.3.0 (build 5). The 143 simulator tests passed, including 13 new tests. Checked a Spring 2027 CMSC132 section, the agenda and deadlines, term progress and GPA inputs in the simulator. The weekly screenshot is in `docs/screenshots/week.png`. Live personal calendars and notification delivery still need device checks.

## [2026-12-29] change | Adaptive layouts on iPhone Duo
Enabled both iPhone landscape orientations. The [[academic-planning]] date selector and [[campus-map]] details use side panels in wide windows. Updated [[ui]] feed rows, Today and the [[full-story]] reading column. The Duo simulator exposed clipping in the large Chinese date picker. Fixed it and retested in Simplified Chinese at the largest accessibility size. See [[gotchas]] and [[testing-and-debugging]] for display limitations.

## [2026-12-29] change | Keep regular iPhones in portrait
Scoped landscape support to expanded displays through the app delegate. Added portrait and resizing regression cases to CampusLayoutTests. The entire suite passed on iPhone 17e and iPhone 18 Pro Max (148 tests each). Checked week switching and Today, event list and detail, the campus map and large text on the 17e. Checked the Simplified Chinese welcome and weekly schedule on Pro Max. See [[ui]] and [[testing-and-debugging]].

## [2026-12-29] change | Prepare 1.3.1
Set the app and widget to 1.3.1 (build 6) for the adaptive [[ui]] work in [PR 20](https://github.com/kinghua0629/Terp-Daily/pull/20). Added release notes and linked the README to the changelog. See [[ci-and-releases]].

## [2026-12-29] change | Campus planning and personalized updates for 1.4.0
Implemented all four items in [Issue 18](https://github.com/kinghua0629/Terp-Daily/issues/18) on branch `version-1.4.0` and set the app and widget to 1.4.0 (build 7): walking time estimates between consecutive classes (`ClassTransfer`, `CampusWalkRouter`) in [[academic-planning]], [[class-schedule]] previews and [[today]]; opt-in class Live Activities (`ClassActivityAttributes`, `ClassLiveActivityWidget`, `ClassLiveActivityManager`) on the Lock Screen and Dynamic Island; saved searches and deduplicated refresh alerts (`SavedSearch`, `SavedSearchMatcher`, `SavedSearchesView`) in [[refresh-pipeline]] and [[notifications]]; and the personalized Morning Brief (`MorningBrief`, `CampusWeather` via Open-Meteo) with offline and non-AI fallback ([[daily-brief]]). Added English and Simplified Chinese strings in both catalogs and 9 new tests in `CampusPlanningV14Tests` (157 total passing in the iOS 27.3 simulator). Live Activity Lock Screen/Dynamic Island rendering and on-device Apple Intelligence summaries still require a physical iPhone.

## [2026-12-29] change | Review fixes before the 1.4.0 pull request
Reviewed the 1.4.0 branch and fixed what turned up. The Live Activity stayed on an ended class at 0:00 and its timer cut off the title; it now moves to the next class at `staleDate` ([[class-schedule]]). A search saved from All could alert for old items in categories All hides ([[notifications]]). Today could briefly show the previous pair's walking time ([[today]]). Added 2 tests (159 total). See [[gotchas]].
