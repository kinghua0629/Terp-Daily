---
type: component
tags: [ai, foundation-models, today]
updated: 2026-12-27
sources: [raw/2026-12-27-remaining-goals-request.md]
---
# Daily brief

A few sentences below [[today]] on what's worth knowing, written on the device by the same model as the [[summarizer]]. Code: `UMDEvents/AI/DailyBrief.swift`, `UMDEvents/Views/DailyBriefSection.swift`, `AppEnvironment.updateBrief`.

- **Written from** up to 8 stories of the last 48 hours and up to 5 events still to come today, from enabled sources and the user's interests. With fewer than 3 items there is no brief.
- **Each sentence belongs to one item.** The model returns item numbers, numbers that weren't in the list are dropped, and the row opens that story. A sentence can still be wrong, so the footer says to check. Times and places come from the event, not the model.
- **Left out**: safety alerts (never rewritten by AI, [[umd-alerts]]), away games and stories without a known date.
- **When**: once per campus day, after a refresh with the app open. Never in the background, where time is short. Two failures end it for the day; temporary errors don't count. The header button writes it again.
- Without Apple Intelligence nothing is shown. Settings → Apple Intelligence can turn it off.

**Not yet verified**: what the model writes, since no model is available in the simulator or on this Mac ([[gotchas]]). `-sampleBrief` fills the section with plain titles to check its layout ([[testing-and-debugging]]).
