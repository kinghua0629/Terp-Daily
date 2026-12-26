---
type: component
tags: [deadlines, reminders, schedule]
updated: 2026-12-26
sources: [raw/2026-12-26-registration-deadlines-request.md]
---
# Registration deadlines

More → Registration Deadlines (also in Settings) lists the Registrar's add, drop, refund and withdrawal dates with the days left. Code: `UMDEvents/Events/RegistrationDeadlines.swift`, `UMDEvents/Views/RegistrationDeadlinesView.swift`.

- **Dates are bundled**, like the exam timetable in [[class-schedule]], and only cover Spring 2027 so far. **Add each term when the Registrar posts it.** Its page address uses its own term number, so there is no address to build for a new term. Corrections aren't picked up, and the page says so. 12-week, winter and summer classes have other dates and are left out.
- **Who gets reminded**: until the user picks a lead time, only people with a class saved for a term that has deadlines (1 day before). Others see the list without being notified.
- **Which ones**: a bell on each row. Cancel, full-refund drop, add/drop and W drop are on by default; graduation, waitlist and withdrawal refunds are off, because few students need them. Choices are stored per kind (`AppSettings.deadlineChoices`), so they carry over to the next term.
- **When**: 9 a.m. campus time, on the chosen day and again on the last day. The page gives no time of day. Deadlines on the same day share a notification.
- They go through `EventReminders` and share its limit with saved events and exams. Tapping one opens the list through `AppEnvironment.pendingDeadlines`. See [[notifications]].
