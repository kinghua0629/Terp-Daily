# UMD Events

[![CI](https://github.com/kinghua0629/UMD-Events/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/kinghua0629/UMD-Events/actions/workflows/ci.yml)

A SwiftUI iPhone app for UMD news and campus events. Feeds, full stories, optional Apple Intelligence summaries, translation, bookmarks and schedule matching run locally.

## Screenshots

| Today | Events | Full story |
| :---: | :---: | :---: |
| <img src="docs/screenshots/today.png" width="240" alt="The All tab with a Today section listing the next three campus events"> | <img src="docs/screenshots/events.png" width="240" alt="Events with free food and schedule filters, each marked as available"> | <img src="docs/screenshots/story.png" width="240" alt="A sample story with its summary, a button for the original page and the full text"> |
| What's next, and events that fit before it | Filter by free food or your schedule | Read the whole story in the app (sample text) |

| Class schedule | Campus map | Registration deadlines |
| :---: | :---: | :---: |
| <img src="docs/screenshots/classes.png" width="240" alt="Two classes with their final exams and a warning that the exams overlap"> | <img src="docs/screenshots/map.jpg" width="240" alt="Campus map with building codes on pins"> | <img src="docs/screenshots/deadlines.png" width="240" alt="Spring 2027 registration deadlines with reminder bells"> |
| Class times, and final exams that clash | Find a building by name or code | Days left, with reminders you choose |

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

GitHub runs the same tests on every pull request and push to `main`. Each push to `main` also updates the [nightly build](https://github.com/kinghua0629/UMD-Events/releases/tag/nightly), and publishing a release adds an unsigned `.ipa` to it. An iPhone won't install these files until they are signed with an Apple account, and the widget may show no data if the signing tool changes the App Group. Building from source in Xcode avoids both.

## Plan an event

- The Today section at the top of All shows your next class, exam or saved event and suggests events that end before it, with 10 minutes free on both sides.
- On an iPhone with Apple Intelligence, the Daily Brief below it sums up the day. Each sentence opens its story.
- In Events, combine Free Food, Fits My Schedule and Saved Only. Use the filter menu for Today, Tomorrow and This Weekend in Maryland time. Swipe right to bookmark a listing or tap the bookmark in its details.
- Add your classes in Settings → Class Schedule, or allow full calendar access with Check My Schedule. Either one is enough to find conflicts. Conflicts stay on this device. Check for Changes compares your classes with the current listing, and tapping a class under Final Exams lets you enter the confirmed time and room. Back-to-back events and breaks under 15 minutes are flagged but still fit.
- Bookmark an event to get a reminder before it starts and an alert if the organizer moves or cancels it. Set the time or turn these off in Settings → Saved Events.
- Add to Calendar opens a system draft. Check the proposed alert, time and location before saving. Events without a valid end use one hour. Organizer edits update the app on refresh but do not change calendar copies.
- Refresh once, then add UMD Events to the Home or Lock Screen. The widget shows the next public campus event and, when space allows, a news headline. Edit it to show free food or news instead. A second widget shows your next classes. Tap a listing to open its details.
- Add the UMD Events button to Control Center to open a screen you choose. News and events also appear in the iPhone's search.

See [the project wiki](wiki/index.md) for architecture and device checks.
