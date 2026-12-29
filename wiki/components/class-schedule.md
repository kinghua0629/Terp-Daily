---
type: component
tags: [events, classes, schedule]
updated: 2026-12-29
sources: [raw/2026-12-25-schedule-games-alerts-request.md, raw/2026-12-26-siri-exams-request.md, raw/2026-12-26-beta-3-ideas-request.md, raw/2026-12-27-remaining-goals-request.md, raw/2026-12-28-academic-planning.md, raw/2026-12-29-version-1-4-0-request.md]
---
# Class schedule

More → Class Schedule (also in Settings) lets the user pick their sections, so [[event-planning]] can spot conflicts without classes being in Apple Calendar or calendar access being granted. Code: `UMDEvents/Events/ClassSchedule.swift`, `UMDEvents/Views/ClassScheduleView.swift`.

- **Lookup**: `CourseCatalog` asks umd.io, an unofficial public API, and Testudo's public section list (`UMDEvents/Events/TestudoPage.swift`) at the same time. Testudo wins where both have a section, and it alone knows when a class starts and ends. Either one is enough, except in summer. Only the course code and term are sent. No Testudo login.
- **Average GPA**: a search also shows the course's average from PlanetTerp, a student-run site (`UMDEvents/Fetching/CourseGrades.swift`). It covers all past semesters and instructors. Nothing is shown if the site doesn't answer.
- **Storage**: picked sections live in `AppSettings.classes` (UserDefaults, on the device). They are a copy, see Changes below. Adding another section of the same course and term replaces the first.
- **Term dates**: `AcademicTerm.all` is typed in from the Provost's calendar through Spring 2029, because the API has none. Terms not listed can't be picked. Extend the table each year. Summer sessions overlap, so a summer class needs its own dates (`ClassSection.first`/`last`) and can’t be added from umd.io alone. 12-week and half-term classes use them too.
- **Busy time**: `Schedule.classBlocks` expands weekly meetings in campus time and skips breaks. `CalendarAccess` merges them with calendar entries. [[siri]] and the class widget ([[event-planning]]) use the same blocks.

## Changes
Check for Changes (`UMDEvents/Events/ClassCheck.swift`) looks up every saved section again and compares times, rooms and dates. Dates that couldn’t be read aren’t a change. It only runs when asked.

- Term, course and full section number must match, because the lookup also returns longer numbers.
- Each difference is shown next to the saved version and replaces it only after Update. Conflicts and exam reminders follow.
- A missing section or failed lookup is reported as such, never as a cancellation: umd.io can have gaps.
- A new instructor alone isn't reported.

## Final exams
`UMDEvents/Events/FinalExams.swift` works out each exam from the section. The timetable comes from the Registrar's page ([[registrar-dates]]); Spring 2027 is also bundled.

- Order: common exam by exact course code, then the evening rule (6 p.m. or later), then the standard table by the lecture's days and start time.
- No time is shown when the table doesn't settle it: other start times, mixed days, a lecture without a set time, Thursday evenings (the exam period has two Thursdays), a class that ends before the term does, or a term without a table. A missing time is better than a wrong one.
- The app can't know whether a class has a final or where it is, so the text points to Testudo.
- **Corrections**: tapping a class lets the user enter the room, set the time or say there is no final (`ExamCorrection`, `UMDEvents/Views/ExamEditor.swift`). This also works for terms without a table. Conflicts, reminders, [[today]] and Siri all read exams through `FinalExam.all(for:corrections:)`; a caller that leaves out the corrections shows the wrong time. They belong to a section. Removing the class deletes its corrections. When switching, choose whether to carry them over.
- "IRB0324" is stored as "IRB 0324" so the [[campus-map]] finds it. Chinese keyboards drop the space.
- Overlapping exams and more than three in a day are flagged. Exams also count as busy time.
- Reminders: 1 day (default), 3 days or 1 week before, plus one an hour before. They share `EventReminders` and its 60-notification limit with saved events. See [[notifications]].

## Section preview
Selecting a search result opens `UMDEvents/Views/SectionPreviewView.swift` before any write. `UMDEvents/Events/SectionPreview.swift` compares dated meetings and exams with the other courses in the term. Excluding the outgoing section prevents self-conflicts. Meetings that touch give a zero-minute gap. Gaps below 15 minutes are flagged on either side, and a recurring conflict shows one example. Unknown times are identified. This check only compares saved classes and exams.

Keeping exam settings previews the old correction against the new section, including a no-final choice. Discarding a correction requires explicit confirmation. Cancelling the preview never calls `AppSettings.addClass`. Saving changes the local plan only. `SectionPreviewView` also resolves walking times via `ClassTransfer` and `CampusWalkRouter` for non-overlapping gaps (including 15–30 minute cross-building gaps when walking makes the transfer tight), showing the gap alone when a route is unavailable. See [[academic-planning]].

## Live Activities
`Shared/ClassLiveActivity.swift`, `UMDEventsWidget/ClassLiveActivityWidget.swift` and `UMDEvents/Events/ClassLiveActivityManager.swift` provide an opt-in (`AppSettings.liveActivitiesEnabled`, default off) Live Activity showing the current class or final exam, time remaining and next classroom on the Lock Screen and Dynamic Island. `NSSupportsLiveActivities` is enabled in `UMDEvents/Info.plist`. Tapping opens the next (or current) classroom building on [[campus-map]]. `ClassActivityPlanner.reconcile` starts the activity only in the foreground when opted in, updates it when the schedule changes or advances, and ends it when opted out or when today's schedule ends.

There is no push server, so nothing runs at the moment a class ends. `staleDate` is that moment, and iOS then draws the widget once more with `isStale`. `ContentState.shown(at:)` uses that redraw to move to the next class (or "No more classes today"). It works once per update: after that the activity waits for the app to open or a [[background-refresh]]. In the iOS 27.3 simulator the redraw came 75 seconds after `staleDate`. The system ends an activity after 8 hours but keeps it listed, so `ClassLiveActivityManager` only updates active or stale ones and replaces the rest.

Checked in the simulator on 2026-12-29: Lock Screen, compact and expanded Dynamic Island, and the move to the next class. Not yet verified on a device.
