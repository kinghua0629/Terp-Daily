---
type: component
tags: [exams, deadlines, parsing]
updated: 2026-12-27
sources: [raw/2026-12-27-remaining-goals-request.md]
---
# Registrar dates

Downloads the exam timetable and the registration deadlines, so [[class-schedule]] and [[registration-deadlines]] follow new terms and corrections without an app update. Code: `UMDEvents/Events/RegistrarDates.swift`.

- **When**: at most once a day, alongside a refresh. The result is stored, and the bundled Spring 2027 dates remain the fallback.
- **Strict on purpose**: a wrong exam time is worse than none. A page is rejected as a whole if the term, a weekday, the date range, a course label or a note isn't understood, or an expected deadline is missing. The previous dates then stay.
- **Which term**: the exam page says it in its heading; the deadline page's menu maps terms to its own numbers.
- A new list reschedules the reminders ([[notifications]]).
- If the Registrar changes the layout, dates silently stop updating. The deadline page in the app then still shows the last ones read. Compare with the site at the start of each term.
