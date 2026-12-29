# Terp Daily

[![CI](https://github.com/kinghua0629/Terp-Daily/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/kinghua0629/Terp-Daily/actions/workflows/ci.yml)

Terp Daily helps University of Maryland students plan their week, find campus events between classes and read campus news. It runs on iPhones with iOS 26 or later and supports English and Simplified Chinese. Your schedule, bookmarks and GPA estimates stay on your iPhone. Apple Intelligence summaries are optional.

**[New in 1.4.0](CHANGELOG.md#140-2026-12-29)** · [Plan a semester](#plan-a-semester) · [Find events](#plan-an-event) · [Run and test](#run-and-test)

## Screenshots

| Today | Events | Full story |
| :---: | :---: | :---: |
| <img src="docs/screenshots/today.png" width="240" alt="The All tab with a Today section listing the next three campus events"> | <img src="docs/screenshots/events.png" width="240" alt="Events with free food and schedule filters, each marked as available"> | <img src="docs/screenshots/story.png" width="240" alt="A sample story with its summary, a button for the original page and the full text"> |
| What's next, and events that fit before it | Filter by free food or your schedule | Read the whole story in the app (sample text) |

| Weekly schedule | Class schedule | Registration deadlines |
| :---: | :---: | :---: |
| <img src="docs/screenshots/week.png" width="240" alt="A week in February with CMSC132 meetings on Monday, Wednesday and Friday and a Tuesday registration deadline"> | <img src="docs/screenshots/classes.png" width="240" alt="Two classes with their final exams and a warning that the exams overlap"> | <img src="docs/screenshots/deadlines.png" width="240" alt="Spring 2027 registration deadlines with reminder bells"> |
| See your week at a glance | Spot overlapping finals | Days left, with reminders you choose |

## Plan a semester

Open **More** and look under **Academic Planning**.

1. **Class Schedule** — Pick a term and search for a course such as `CMSC132`. Tap a section to preview class and final exam conflicts, available gaps and walking times between known campus buildings. When switching sections, choose **Keep my exam settings** to carry over your corrections. The app asks before discarding them. Opt in to **Class Live Activity** to track your current class, time remaining and next classroom on the Lock Screen and Dynamic Island. Saving edits your local timetable. Register through Testudo.
   Use **Check for Changes** to compare saved classes with current listings. Tap a class under **Final Exams** to enter a confirmed time and room.
2. **Weekly Schedule** — Browse Monday through Sunday in Maryland time, with walking time estimates and tight-transfer warnings between consecutive classes. Tap a day to focus on it or **Full Week** to see all seven days. Classes, exams, saved events and standard registration deadlines work without Calendar permission. Full access adds busy calendar entries.
3. **GPA Calculator** — Choose undergraduate or graduate, then import course names from your schedule or add them manually. Enter credits and expected grades. For a cumulative estimate, enter your previous GPA and the credits that counted toward it. Check the [Registrar’s rules](https://www.registrar.umd.edu/grades-records/grades/gpa-calculation) for repeats and eligible courses.
4. **Term Progress** — Choose a term to see the percentage of calendar days completed, including breaks, through the last day of classes. The next break and your next known final have separate countdowns.

## Plan an event

- The Today section at the top of All shows your next class, exam or saved event and suggests events that end before it, with 10 minutes free on both sides.
- The **Morning Brief** below Today combines College Park weather (Open-Meteo), today’s classes, saved events and campus headlines. It works offline and without Apple Intelligence, using on-device AI summaries when available. Turn it off in Settings.
- Save any query and filter combination (such as “career fair” with **Fits My Schedule**) to reopen live matches from **Search** and optionally receive deduplicated refresh alerts for new matches.
- The app, event widget and Siri use Maryland time for events, even when you travel.
- In Events, combine Free Food, Fits My Schedule and Saved Only. Use the filter menu for Today, Tomorrow and This Weekend. Swipe right to bookmark a listing or tap the bookmark in its details.
- **Fits My Schedule** uses your saved classes or, with permission, your calendar. Back-to-back events and gaps under 15 minutes are flagged but still fit.
- Tap a recognized building in an event or class to open the [campus map](docs/screenshots/map.jpg). You can also search by building code in **More → Campus Map**.
- Bookmark an event to get a reminder before it starts and an alert if the organizer moves or cancels it. Set the time or turn these off in Settings → Saved Events.
- Add to Calendar opens a system draft. Check the proposed alert, time and location before saving. Events without a valid end use one hour. Organizer edits update the app on refresh but do not change calendar copies.
- Refresh once, then add Terp Daily to the Home or Lock Screen. The widget shows the next public campus event and, when space allows, a news headline. Edit it to show free food or news instead. A second widget shows your next classes. Tap a listing to open its details.
- Add the Terp Daily button to Control Center to open a screen you choose. News and events also appear in the iPhone's search.

## Add a feed

In **Settings → Add Custom Feed**, enter a name and an HTTPS address for an RSS, Atom or iCalendar feed. Terp Daily converts `webcal://` to HTTPS. Version 1.3.0 also upgrades existing HTTP subscriptions in place. If a feed stops updating, check whether its publisher supports HTTPS.

## Run and test

Use Xcode with the iOS 26 SDK or later and an installed iPhone simulator runtime. No package installation or server is required. Open `UMDEvents.xcodeproj`, select the **UMDEvents** scheme and an iPhone, and press Run. Replace the simulator name below if needed.

```sh
xcodebuild test -scheme UMDEvents -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build
xcodebuild -scheme UMDEvents -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
python3 tools/wiki_lint.py
```

For device installation or distribution, use an Apple development team that supports App Groups. Both the app and widget must be provisioned for `group.com.kinghua.UMDEvents`. If using a different group, update both `Shared/Campus.entitlements` and `Shared/CampusSnapshot.swift`. Keep the widget bundle ID under the app's bundle ID. For a signed archive use Xcode Product → Archive or run the following with signing configured.

```sh
xcodebuild archive -scheme UMDEvents -configuration Release -destination 'generic/platform=iOS' -archivePath build/UMDEvents.xcarchive
```

GitHub runs the same tests on every pull request and push to `main`. Each push to `main` also updates the [nightly build](https://github.com/kinghua0629/Terp-Daily/releases/tag/nightly), and publishing a release adds an unsigned `.ipa` to it. An iPhone won't install these files until they are signed with an Apple account, and the widget may show no data if the signing tool changes the App Group. Building from source in Xcode avoids both.

See [the project wiki](wiki/index.md) for architecture and device checks.
