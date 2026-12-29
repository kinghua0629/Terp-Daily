# Wiki index

Catalog of every page. Read this first when answering a question; update it on every ingest.
Format: `[[page]]` — one-line summary.

## Overview
- [[overview]] — what the app is, constraints, how it works, current status
- [[gotchas]] — bugs hit, simulator limitations, lessons learned
- [[improvement-backlog]] — fixed and open bugs, plus feature ideas, from the 2026-12-25 review
- [[beta-3-ideas]] — activities between classes, schedule corrections and widget options after Beta 2; all built
- [[next-feature-options]] — section change preview, week view, event invitations and saved searches after 1.2.1

## Sources (entities)
- [[maryland-today]] — official news; HTML scrape (no RSS), dates from article pages
- [[diamondback]] — student newspaper; WordPress RSS with full content
- [[terplink-events]] — public events ICS; 12 h–60 d window, not auto-summarized
- [[terps-home-games]] — umterps.com calendar; home games shown as events, away games as an option
- [[umd-alerts]] — safety alerts; limited download, no AI, own notifications
- [[maryland-athletics]] — umterps.com RSS; sports
- [[umd-cs]] — CS department RSS at /feeds/news/all (beware the HTML "rss.xml")
- [[umd-engineering]] — Clark School; HTML scrape, truncated titles and date-prefixed cards

## Components
- [[academic-planning]] — weekly schedule, section previews, term progress and GPA estimates
- [[today]] — what's next, and events that fit before it
- [[daily-brief]] — a few AI sentences on the day, each linked to its story
- [[event-planning]] — bookmarks, reminders, schedule matching, calendar drafts, widgets and the Control Center button
- [[class-schedule]] — section lookup, summer and part-term dates, course GPA, busy time, changes, final exams and corrections
- [[registration-deadlines]] — add, drop and refund dates with reminders
- [[registrar-dates]] — downloading exam times and deadlines, and when a page is rejected
- [[siri]] — App Intents, spoken phrases, what Siri can answer
- [[campus-map]] — building data, codes, matching event locations and classes, library hours
- [[story-images]] — where photos come from, sizes, caching
- [[refresh-pipeline]] — fetch → insert → prune → fill dates → summarize → notify
- [[summarizer]] — Foundation Models, @Generable summary, language and fallback rules
- [[translation]] — on-device translation of stories and list titles for non-English systems
- [[full-story]] — the whole text in the app: where it comes from, format, fallbacks
- [[spotlight]] — stories in the iPhone's search
- [[feed-parsing]] — RSS/Atom, iCal, HTML list scraping, article extraction
- [[data-model]] — FeedSource, Article (@Model), AppSettings
- [[background-refresh]] — BGAppRefreshTask scheduling and debugging
- [[notifications]] — one-per-refresh local notifications, readiness, deep link
- [[ui]] — tabs, list, detail, settings
- [[localization]] — string catalogs, follow-the-system language rule

## Decisions
- [[local-only-no-server]] — no backend; iOS controls refresh timing
- [[regex-html-instead-of-swiftsoup]] — zero dependencies
- [[terplink-instead-of-calendar]] — calendar.umd.edu has no feed
- [[bottom-tab-navigation]] — categories as a bottom Liquid Glass tab bar
- [[native-swiftui-over-cross-platform]] — Liquid Glass and Apple-only APIs
- [[bundle-identifier]] — com.kinghua.UMDEvents
- [[app-name]] — Terp Daily, formerly UMD Events; internal names unchanged

## Guides
- [[adding-a-source]] — probing feeds, DefaultSources, htmlList rules
- [[ci-and-releases]] — GitHub Actions tests, nightly builds, the package added to releases
- [[testing-and-debugging]] — test/launch/screenshot/sqlite recipes, device-only checks

## Raw sources (immutable, in `raw/`)
- `raw/2026-11-02-initial-plan.md` — the approved implementation plan
- `raw/2026-11-02-user-decisions.md` — the user's requirements and follow-up requests
- `raw/2026-11-02-feed-probe.md` — which UMD URLs have feeds, plus HTML structure notes
- `raw/2026-11-02-simulator-findings.md` — what the simulator can't do

- `raw/2026-11-02-welcome-search-request.md` — welcome, interest selection, global and per-section search/filter request

- `raw/2026-11-02-search-tab-clarification.md` — global search belongs in the final navigation item

- `raw/2026-11-02-centered-search-request.md` — center the bottom search item

- `raw/2026-11-02-duplicate-navigation-report.md` — duplicate navigation layer after centering search

- `raw/2026-11-02-native-tabs-request.md` — restore system-native navigation instead of a custom bar

- `raw/2026-12-25-event-planning.md` — event planning priorities
- `raw/2026-12-25-bug-fix-request.md` — fix the reviewed bugs before adding features
- `raw/2026-12-25-saved-event-alerts-request.md` — go-ahead for the longer event window and saved-event alerts
- `raw/2026-12-25-widget-test-request.md` — request to test the widget
- `raw/2026-12-25-schedule-games-alerts-request.md` — go-ahead for class schedule, games and alerts, with probes
- `raw/2026-12-25-feed-images.md` — first request for pictures
- `raw/2026-12-25-images-map-request.md` — story images and campus map, with building data probes
- `raw/2026-12-26-feature-ideas-probe.md` — feature ideas request with data source probes
- `raw/2026-12-26-siri-exams-request.md` — Siri and final exam reminder requests, with the exam rules
- `raw/2026-12-26-next-ideas-probe.md` — request for further ideas, with Spring 2027 registration dates
- `raw/2026-12-26-registration-deadlines-request.md` — deadline reminder request, with the Spring 2027 dates
- `raw/2026-12-26-beta-3-ideas-request.md` — request to build the Beta 3 ideas, with poster and section probes
- `raw/2026-12-26-github-actions-request.md` — request for test and packaging Actions, with runner findings
- `raw/2026-12-26-nightly-request.md` — request for a nightly build of every commit
- `raw/2026-12-26-required-tests-request.md` — request to block merging until the tests pass
- `raw/2026-12-26-full-story-request.md` — request to read whole stories in the app, with article page probes
- `raw/2026-12-26-version-1-1-0-request.md` — request for version 1.1.0 and a changelog
- `raw/2026-12-27-remaining-goals-request.md` — request to finish the open goals, with data source probes
- `raw/2026-12-27-version-1-2-0-request.md` — request for version 1.2.0
- `raw/2026-12-27-rename-request.md` — request for a new name, with an App Store probe
- `raw/2026-12-27-version-1-2-1-request.md` — request for version 1.2.1
- `raw/2026-12-28-next-features.md` — feature review request and open items from issue 8
- `raw/2026-12-28-academic-planning.md` — v1.3.0 feature and bug fix request
- `raw/2026-12-29-iphone-duo.md` — iPhone Duo layout request following 1.3.0
- `raw/2026-12-29-iphone-regression.md` — preserve the regular iPhone layout while adapting to Duo
- `raw/2026-12-29-version-1-3-1-request.md` — merge PR 20 after CI and publish v1.3.1
- `raw/2026-12-29-version-1-4-0-request.md` — v1.4.0 feature implementation request from issue 18 and weather probes
