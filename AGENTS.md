# Repository Guidelines

Terp Daily is an iOS 26+ app built with SwiftUI and SwiftData. It collects UMD news, events, sports
and department stories, summarizes them on device with Apple Intelligence (Foundation Models),
translates them with the Translation framework and sends local notifications. It has no backend or
third-party dependencies. Start with `wiki/index.md`, then read `wiki/overview.md` for current status.

## Project Structure & Module Organization

- Keep app code in `UMDEvents/`, event planning and calendar services in `UMDEvents/Events/`,
  SwiftUI views in `UMDEvents/Views/` and Swift Testing suites in `UMDEventsTests/*Tests.swift`.
- Keep widget code in `UMDEventsWidget/` and cross-target types in `Shared/`.
- Xcode uses folder-synchronized groups. Adding files under `UMDEvents/` or `UMDEventsTests/`
  requires no `project.pbxproj` edit. Xcode excludes `UMDEvents/Info.plist` from resources and
  merges it with generated keys.
- Keep the project wiki up to date using the workflows below.

## Build, Test, and Development Commands

See `README.md` for Xcode setup, build, archive, test and device provisioning commands.

```sh
# Build and run all tests
xcodebuild test -scheme UMDEvents -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build

# Run a single suite or test from UMDEventsTests/ParserTests.swift. Keep the trailing () for functions.
xcodebuild test -scheme UMDEvents -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build \
  '-only-testing:UMDEventsTests/ICalParserTests'
xcodebuild test -scheme UMDEvents -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build \
  '-only-testing:UMDEventsTests/ICalParserTests/unfoldsLines()'

# Check the wiki after documentation changes
python3 tools/wiki_lint.py
```

To probe live feeds on macOS without a simulator, write a top-level `main.swift` and compile it
with the fetching code from the repository root.

```sh
swiftc main.swift UMDEvents/Fetching/*.swift UMDEvents/Models/FeedSource.swift \
  UMDEvents/Models/DefaultSources.swift UMDEvents/Events/EventPlanning.swift -o /tmp/terp-feed-check
/tmp/terp-feed-check
```

## Testing Guidelines

- Include Swift Testing tests for new behavior and regressions. Run relevant checks before
  submitting changes and identify any outstanding device-only checks.
- For DEBUG builds, pass `-skipNotificationPrompt`, `-openArticle <articleID>` or `-sampleBrief`
  to `xcrun simctl launch`. The sample Daily Brief uses plain titles because the simulator lacks
  the model. Add `-AppleLanguages "(zh-Hans)"` to test Chinese. See
  `wiki/guides/testing-and-debugging.md` for launch, screenshot and SQLite examples.
- Verify AI summaries and translation on a device. The simulator reports `modelNotReady` for
  summaries and `.unsupported` for every translation pair. The UI forces the translation button
  to appear under `targetEnvironment(simulator)`.

## Coding Style & Naming Conventions

- Follow existing Swift conventions. The project uses Swift 5 language mode. Keep UI types on `@MainActor`.
- For new Swift files, run `xcrun swift-format format -i <file>` and
  `xcrun swift-format lint --strict <file>` with the repository configuration. Keep formatting changes scoped.
- Use SwiftUI literals or `String(localized:)` for user-facing strings. Manually add each new key
  and its Simplified Chinese (`zh-Hans`) translation to the relevant target's catalog,
  `UMDEvents/Localizable.xcstrings` or `UMDEventsWidget/Localizable.xcstrings`.
  `xcodebuild` does not synchronize the catalogs.

## Architecture

- **SwiftData contexts.** The `@MainActor` singleton `AppEnvironment` in `UMDEvents/App/` owns the
  `ModelContainer`. Views read through `@Query` on the main context. Reserve main-context writes
  for on-screen actions such as summarizing or translating a story and deleting a custom source.
  `RefreshPipeline` is a `@ModelActor` with its own context for all refresh reads and writes.
- **Refresh order.** In `UMDEvents/Background/RefreshPipeline.swift`, fetch sources in parallel,
  insert new articles, update tracked events and prune old items. Send safety alerts and saved-event
  changes before slower work. Fetch pages for missing dates or photos without AI, enrich and
  summarize the newest eligible stories, then send a single digest. Pull-to-refresh allows 10
  summaries. The same pipeline limits `BGAppRefreshTask` to 3 because it has about 30 seconds.
- **Feed configuration.** A `FeedSource` uses `.rss`, `.ical` or `.htmlList(HTMLListRule)`. For sites
  without feeds, the HTML rule matches absolute link URLs with a regex and uses an aria-label
  title prefix. Define built-ins in `UMDEvents/Models/DefaultSources.swift`. User feeds live in
  `AppSettings` (UserDefaults). Every parser emits `FetchedItem`. Keep HTML handling regex-based
  in `UMDEvents/Fetching/HTMLText.swift` without adding SwiftSoup.
- **Article identity.** Preserve the `"<sourceID>|<guid>"` format and keep source IDs stable.
  Changing an ID can reinsert articles and trigger duplicate notifications. For notification
  deep links, `AppDelegate` forwards the article ID to `AppEnvironment.pendingArticleID`.
  `ContentView` uses the source ID prefix to select the tab.
- **Summary and translation.** Display `aiSummary`, then `rawSummary` from the feed or
  `og:description`, then the start of `content`. The `Summarizer` actor uses the system language
  when supported and English otherwise. Stop retrying after two failures. Translate only the
  original title, summary and full text because the AI summary is already localized.

## Invariants

- Suppress backlog notifications on a source's first successful fetch using
  `AppSettings.knownSourceIDs`. Mark items as notified even when their category is disabled.
- Never auto-summarize events. Event notifications default to off. Keep `Article.dateIsEstimated`
  false for events with `eventStart` so they do not crowd out undated stories.
- Keep the bundle ID `com.kinghua.UMDEvents` and background task ID `com.kinghua.UMDEvents.refresh`
  in sync across `UMDEvents.xcodeproj/project.pbxproj`, `UMDEvents/Info.plist` and
  `RefreshScheduler.taskIdentifier`.

## Commit & Pull Request Guidelines

Use concise, imperative commit subjects, such as `Add event listing view`, and keep commits focused on one change. Pull requests should explain the purpose, summarize implementation changes, link relevant issues, and describe validation performed. Include screenshots for visible interface changes and note any setup requirements.

## Security & Configuration

Never commit credentials, API keys, or private data. Keep local configuration out of version control and provide placeholder configuration examples when needed.

## Wiki Schema

The project follows the [LLM Wiki pattern](https://gist.github.com/karpathy/442a6bf555914893e9891c11519de94f).

| Layer | Path | Ownership |
|---|---|---|
| Raw sources | `raw/` | Humans contribute sources. Agents may capture conversations or probe results verbatim. Never edit or delete existing raw files. |
| Wiki | `wiki/` | Only agents write pages. Humans can read them by opening the repository as an Obsidian vault. |
| Schema | `AGENTS.md` | Humans and agents maintain these rules together. |

### Layout

- `wiki/index.md` catalogs every page by category using `[[page]] — one-line summary`. Read it first.
- `wiki/log.md` is append-only. Start each entry with `## [YYYY-MM-DD] <op> | <title>`.
  Use `ingest`, `query`, `lint` or `change` for the operation.
- `wiki/overview.md` describes the project and current status.
- `wiki/sources/` has one page per news source.
- `wiki/components/` has one page per subsystem, including parsing, refresh, summarization, translation and UI.
- `wiki/decisions/` records context, decision and consequences in ADR format with `status` in frontmatter.
- `wiki/guides/` contains how-to guides.
- `wiki/gotchas.md` records bugs and lessons learned.

### Page Conventions

- Include YAML frontmatter on every page except the index and log. Set `type`, `tags` and
  `updated` (`date` for decisions). List any raw files used under `sources`.
- Use Obsidian wikilinks such as `[[page-name]]` with unique file stems across the wiki.
  Link related pages generously. Every page needs an inbound link from outside the index and log.
- Reference code by repository-relative path, such as `UMDEvents/Background/RefreshPipeline.swift`.
  Explain the reasoning and non-obvious behavior. Avoid duplicating code.
- Flag unverified claims, including pending device checks. When evidence contradicts a page,
  update it and record what changed.

### Workflows

- **Ingest** (`ingest raw/<file>`). Read the source, summarize key takeaways for the user,
  create or update every affected page (often 5–15), update the index and append an `ingest` entry to the log.
- **Change.** After every code change, update the relevant component, source and decision pages
  without waiting for a request. If a user request or new finding prompted the change, first
  capture it in a dated file under `raw/`. Record bug lessons in `gotchas.md` and append a
  `change` entry to the log.
- **Query.** Start with the index, read relevant pages and answer with `[[links]]`. Save reusable
  comparisons, analyses or decisions as a new page and log the query.
- **Lint.** When asked to lint the wiki or after a large ingest, run `python3 tools/wiki_lint.py`
  to find broken links, orphans, unindexed pages and missing frontmatter. Then read for contradictions,
  compare claims with the code, identify concepts that need their own pages and check `updated`
  dates. Fix issues and append a `lint` entry to the log.
