---
type: component
tags: [ai, foundation-models, today]
updated: 2026-12-29
sources: [raw/2026-12-27-remaining-goals-request.md, raw/2026-12-29-version-1-4-0-request.md]
---
# Daily brief (Morning Brief)

Below [[today]] on the All tab, the **Morning Brief** (`UMDEvents/AI/MorningBrief.swift`, `UMDEvents/Views/DailyBriefSection.swift`) combines four local and live pieces for the current campus day:

- **Weather**: College Park (`38.9869, -76.9426`) forecast from Open-Meteo (`UMDEvents/Fetching/CampusWeather.swift`, no API key). Requests Celsius and formats temperatures with `Measurement<UnitTemperature>` for the user's locale, showing current temperature, WMO condition, daily high/low and precipitation chance. Cached in `AppSettings.campusWeather` for an hour and omitted when stale or offline.
- **Today's classes and finals**: computed locally from [[class-schedule]] and exam corrections; tapping opens the next class building on [[campus-map]].
- **Today's saved events**: up to 3 non-cancelled bookmarked events still ahead today; tapping opens their details.
- **Campus headlines**: when Apple Intelligence is available, uses the on-device AI sentences from `UMDEvents/AI/DailyBrief.swift` (up to 8 recent stories and 5 today events, excluding [[umd-alerts]], away games and undated stories; each sentence linked to its numbered article ID so times/places stay grounded). Offline or without Apple Intelligence, falls back directly to up to 3 recent downloaded headlines / today's events (deduplicated against saved events).

## Refresh & settings
- `AppEnvironment.updateBrief` refreshes weather when stale (or forced) and writes the AI brief once per campus day with the app open (never in background refresh). Two non-temporary AI failures stop retries for the day.
- `SettingsView` exposes the Morning Brief toggle (`AppSettings.showsDailyBrief`) on all devices, not only Apple Intelligence devices.

**Not yet verified**: what the Foundation Models brief writes on a real iPhone, since no model runs in the simulator ([[gotchas]]). `-sampleBrief` fills the AI points with plain titles to check layout ([[testing-and-debugging]]).
