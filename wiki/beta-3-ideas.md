---
type: synthesis
tags: [backlog, events, schedule, widgets]
updated: 2026-12-26
sources: [raw/2026-12-26-feature-ideas-probe.md, raw/2026-12-26-siri-exams-request.md]
---
# Ideas after Beta 2

Proposals from reviewing `60700af`. **All of them were built on 2026-12-26**, after the Beta 3 release. The text below is the original proposal; how it works now is in [[today]], [[class-schedule]] (changes and exam corrections), [[event-planning]] (widget) and [[story-images]] (posters).

## What can I do before my next class?

Start with a compact Today section in All. Keep [[bottom-tab-navigation]] unchanged. Show the next class, exam or saved event, then suggest events that fit before the next commitment. Reuse the same result for an authenticated [[siri]] action. For example, between an 11:50 class end and a 13:00 class start, a 12:00–12:45 lunch fits with a 10-minute buffer on each side. A 12:00–12:55 lunch does not.

- `UMDEvents/Events/CalendarAccess.swift` combines classes, estimated finals and authorized calendar entries. Include confirmed plans explicitly if treating bookmarks as commitments. A bookmark alone does not currently block time. Keep the class-only path usable without calendar permission.
- `Schedule.status` in `UMDEvents/Events/EventPlanning.swift` flags short breaks **before** events and still counts them as fitting. Check both boundaries for recommendations, leaving the existing filter alone. A buffer is not an estimate of walking time. Exclude cancellations, date-only events and uncertain end times from guaranteed fits. Without schedule data, offer ordinary upcoming events.
- Use campus time consistently across midnight and daylight saving transitions. See [[improvement-backlog]] for the existing time zone mismatch. Test back-to-back classes, breaks, overlaps, and the last class of the day.

## Independent options

1. **Check for class changes.** Reuse the [[class-schedule]] lookup on demand. Compare the exact term, course and section, show time or room changes, and ask before replacing local data. A failed lookup or missing section is not a cancellation. Recompute conflicts and exam reminders after acceptance.
2. **Configurable widget.** Offer next event, free food or news via [WidgetKit configuration](https://developer.apple.com/documentation/widgetkit/making-a-configurable-widget). The public snapshot in `Shared/CampusSnapshot.swift` already includes a food flag. Keep personal schedules out of it. Handle empty results and retain current defaults. See [[event-planning]].
3. **Exam corrections.** Let students enter a confirmed room, override an estimated slot or mark no final. Apply changes consistently to [[notifications]], conflicts and Siri. The bundled table only covers Spring 2027.
4. **Event posters.** Connect the existing matching helper in `UMDEvents/Fetching/FeedImage.swift` to the companion RSS feed. The earlier probe matched 17 of 52 calendar events. Keep the calendar authoritative and usable when the poster request fails. See [[story-images]].
