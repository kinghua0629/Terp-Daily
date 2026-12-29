# Changelog

What changed in each version of Terp Daily. Downloads and full notes are on the [releases page](https://github.com/kinghua0629/Terp-Daily/releases).

## 1.4.0 (2026-12-29)

### Added

- **Walking time between classes.** Weekly Schedule, Section Preview and Today estimate walking times between consecutive classes with known campus buildings via Apple Maps, show the available gap and flag tight transfers. When a building or route is unavailable, the gap is shown alone.
- **Class Live Activities.** Opt in from Class Schedule or Settings to show your current class, time remaining and next classroom on the Lock Screen and Dynamic Island. Tapping opens the building on Campus Map. When a class ends, the activity moves on to the next one, usually within a minute or two. Opening the app or a background refresh brings it fully up to date and ends it after your last class.
- **Saved searches and keyword alerts.** Save any search query and filter combination (such as “career fair” with Fits My Schedule) from any tab or the Search tab, recompute matches on open and optionally turn on refresh alerts. Initial backlogs are suppressed, overlapping matches across searches and category digests are deduplicated, and Settings → Notifications controls alerts.
- **Personalized Morning Brief.** Combines today’s classes and finals, bookmarked events, campus headlines and College Park weather from Open-Meteo. Works offline and on devices without Apple Intelligence, enhancing headlines with on-device AI summaries when available.

## 1.3.1 (2026-12-29)

### Changed

- On a wide iPhone Duo display, Weekly Schedule places the date controls beside the agenda. Campus Map shows building details beside the map. Compact windows and accessibility text sizes use a single column.
- Event photos move beside the text when there’s room. The article reader limits line length on wide screens. Regular iPhones keep their portrait layout.

### Fixed

- Long dates fit the weekly schedule at large text sizes. The weekday buttons scroll with the time grid so classes stay under the right day.
- Building details scroll when space is tight, keeping Walking Directions within reach.

## 1.3.0 (2026-12-28)

### Added

- More → Weekly Schedule shows classes, finals, saved events, registration deadlines and authorized calendar plans. Tap a day to focus on it.
- Preview a class before adding or replacing it. Check overlapping meetings, gaps under 15 minutes and final exam conflicts. Changes stay on this iPhone.
- GPA Calculator estimates semester and cumulative GPA. Import course names or enter your own, then enter credits and expected grades.
- Term Progress shows how much of the term has passed, breaks, the last class day and the next known final.

### Fixed

- Event times now use Maryland time in the app, widget and Siri.
- New feeds require HTTPS. Existing HTTP addresses upgrade to HTTPS with the same source IDs. The server must support HTTPS.
- When switching sections, you can keep your exam settings. Discarding them asks for confirmation.

## 1.2.1 (2026-12-27)

### Changed

- **New name: Terp Daily.** The app was called UMD Events. Your data and settings stay, and Siri phrases use the new name. The Chinese name is still UMD 校园资讯.

### Good to know

- Nothing else in the app changed since 1.2.0.
- The project on GitHub is now called Terp-Daily. Old links still work.

## 1.2.0 (2026-12-27)

### Added

- **Daily Brief.** A few sentences on the day's news and events at the top of All, written on the iPhone by Apple Intelligence. Each one opens the story it is about. Turn it off in Settings.
- **Exam times and registration deadlines for later terms.** The app reads them from the Registrar's website once a day, including corrections.
- **Next Class widget.** Shows your next classes and finals. Tap it to find the building on the map.
- **Control Center button.** Opens the screen you choose, such as Events or Campus Map.
- **Stories in Spotlight.** Find news and events from the iPhone's search.
- **Summer terms** in Class Schedule. Classes that run for part of a term now count only on their own dates.
- **Average GPA** for a course when you look up its sections, from PlanetTerp, a student-run site.
- **Today's library hours** on the campus map.
- **Terps away games**, off by default. Turn them on under Events in Settings.

### Good to know

- The Daily Brief needs an iPhone with Apple Intelligence and hasn't been tried on one yet.
- New terms appear after the Registrar posts them. If a page can't be read, the app keeps the dates it already has, so confirm important ones with the Registrar or Testudo.
- Looking up a class sends its course code to umd.io, Testudo and PlanetTerp. Your schedule stays on the iPhone.
- Dining hall menus and live buses aren't available, because no working data source was found.

## 1.1.0 (2026-12-26)

### Added

- **Read whole stories in the app.** The full text appears below the summary, with its subheadings and lists. Open Original Page still takes you to the website.
- **Translate the full story.** Translate now covers the title, the original summary and the full text, all on the device.
- **Translate every title in a list at once.** Use the new translate menu at the top of a list. Show Original Titles switches back at any time.

Translation appears only when your iPhone isn't set to English.

### Improved

- Story text is cleaner. Lists and subheadings are no longer dropped, and website footers, tags and links to other stories are left out. AI summaries use the same text.
- Stories already on your iPhone get their full text the first time you open them. This needs a connection.

### Good to know

- Safety alerts and events look the same as before. A story that is only a video has no full text.
- Translation hasn't been tried on a real iPhone yet, because the iOS Simulator doesn't support it.

## 1.0.0 (2026-12-26)

The first full release: campus news and events, Today, class schedule and final exams, reminders, campus map, Siri, widgets and on-device summaries. See the [release notes](https://github.com/kinghua0629/Terp-Daily/releases/tag/v1.0.0).
