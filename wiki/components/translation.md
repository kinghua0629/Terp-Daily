---
type: component
tags: [component, ai, translation, localization]
updated: 2026-12-26
sources: [raw/2026-11-02-user-decisions.md, raw/2026-11-02-simulator-findings.md, raw/2026-12-26-full-story-request.md]
---
# Translation (Apple Translation framework)

User requirement: when the system language isn't English, offer a **Translate** button.

- `UMDEvents/AI/TranslationSupport.swift`: source is always `en` (all built-in sources are English); the target is
  `Locale.preferredLanguages.first`. `isNeeded` = target language code isn't English. `isSupported()` uses
  `LanguageAvailability().status`; `.supported` (not downloaded yet) counts as available, because the system prompts
  for the download.
- `ArticleDetailView`: the button sits under the title. It translates whatever is still missing in one request: title,
  original summary and the [[full-story]], one block at a time so subheadings and lists survive. After that it toggles
  between "Show Original" and "Show Translation". When only the title is translated, both buttons show.
- `TitleTranslation` adds a toolbar menu to every list. **Translate Titles** covers all titles that match the current filters, in
  batches of 40 from the top. Opening a story pauses it, and it continues when the list returns. **Show Original Titles**
  switches lists, widgets, Siri and event reminders back (`AppSettings.showsOriginalTitles`).
- Results are persisted on `Article` (`translatedTitle`, `translatedSummary`, `translatedContent`, `translationLanguage`). If the system
  language changes, the stored translation is ignored (`hasTranslation(for:)`). A new title, summary or text drops its own translation.
- The configuration is cleared when a request ends. Left set, `.translationTask` would run again each time the screen reappears.
- AI summaries are already in the system language, so they're never translated.
- Runs fully on-device, consistent with [[local-only-no-server]].

⚠️ The **Simulator reports every pair as unsupported**, so the button is force-shown under
`#if targetEnvironment(simulator)`, and tapping it there opens a system sheet saying so, then shows the failure message. Real translations of titles and full stories are not yet verified on a device. Verify on a device ([[gotchas]]).
