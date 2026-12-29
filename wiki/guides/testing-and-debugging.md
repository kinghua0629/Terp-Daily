---
type: guide
tags: [guide, testing]
updated: 2026-12-29
sources: [raw/2026-11-02-simulator-findings.md, raw/2026-12-29-iphone-duo.md, raw/2026-12-29-iphone-regression.md]
---
# Testing & debugging

Current verification status: see [[overview]]. GitHub runs the tests too, see [[ci-and-releases]].

```sh
# unit tests (Swift Testing)
xcodebuild test -scheme UMDEvents -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build
# launch in Chinese, skip the notification prompt, open a story directly (DEBUG-only flags)
xcrun simctl launch <device> com.kinghua.UMDEvents -AppleLanguages "(zh-Hans)" -AppleLocale zh_CN \
  -skipNotificationPrompt -openArticle "diamondback|https://dbknews.com/?p=487323"
xcrun simctl io <device> screenshot out.png
# inspect the store
sqlite3 "$(find "$(xcrun simctl get_app_container <device> com.kinghua.UMDEvents data)" -name default.store)" \
  "select ZSOURCEID, ZDATEISESTIMATED, ZENRICHED, substr(ZTITLE,1,40) from ZARTICLE limit 20;"
```

- **Live feed check without the simulator:** compile the fetching files with a small `main.swift` via `swiftc`
  (`UMDEvents/Fetching/*.swift` + `Models/FeedSource.swift` + `Models/DefaultSources.swift` + `Events/EventPlanning.swift`). Use top-level code, not
  `-parse-as-library`.
- **Must test on a device** (iPhone 15 Pro or newer, Apple Intelligence on): AI summaries, translation, background
  refresh (debugger command in [[background-refresh]]), notification delivery and deep link.
- Simulator limitations are listed in [[gotchas]].

- `UMDEventsTests/FeedFiltersTests.swift` covers multi-term search across fields, combined source/category/read filters, event time boundaries, and welcome/interest persistence using isolated UserDefaults.
- Latest native navigation revision builds successfully. The Chinese welcome page was visually inspected in the simulator; final tab overflow and all filter controls still need interactive visual verification.

- `UMDEventsTests/RegressionTests.swift` has one test per bug in [[improvement-backlog]].
- To see a reminder fire, bookmark an event, then relaunch with `-eventReminderLead <seconds from now to the start, minus 25>`. Launch arguments override settings without saving them.
- For [[event-planning]], check calendar permission denial and grant separately, save a draft with an alert and check that a conflicting class changes the list. Then revoke access and check the filter clears.
- Checked in the iOS 27.3 simulator on 2026-12-25 (English): small and medium widgets with live data, event and news taps after a cold launch, and switching to news when TerpLink is turned off. The Lock Screen widget, Chinese text and signed App Group access are unchecked.
- On a signed build, add both widget sizes and a rectangular Lock Screen widget. Verify an event tap and a news tap open the correct details after a cold launch. Disable the source and confirm the snapshot updates.
- Later on 2026-12-25 all 28 tests passed in the iOS 27.3 simulator; the next note describes the earlier run.
- The 2026-12-25 build environment could compile the iOS test bundle but could not connect to CoreSimulator. All test files ran against the matching models and services in a temporary macOS Swift package.
- To try the class features without saving a class, pass `-classSections "<hex>"` at launch, where the hex is the JSON of `[ClassSection]`. It only lasts for that launch (UserDefaults argument domain).
- To retake the README screenshots (`docs/screenshots/`), set the clock with `xcrun simctl status_bar <device> override --time 9:41`, launch in English with `-classSections` for sample classes (`"<5b5d>"` means none, so Today lists the week's events) and `-disabledSourceIDs` for the news sources, whose photos belong to others. The full story picture uses made-up text: change one row of a temporary simulator's store to `ZID='sample|1'` and open it with `-openArticle`, then delete the row before taking the others. Save with `simctl io <device> screenshot`, resize to 600 px wide, then run `status_bar <device> clear`. Launch arguments leave the saved settings alone.

## iPhone Duo layout checks

Choose an iPhone Duo simulator and run the app with `-skipNotificationPrompt`. Use `xcrun simctl io <UDID> enumerate` to find its displays. The two screens may both be listed. Capture the active screen with `xcrun simctl io <UDID> screenshot --display=<ID> /tmp/week.png`. An inactive display may produce a black capture. Powering on a second display alone did not transfer the app to it in this session.

- In [[academic-planning]], jump to a teaching week, select a day, resize, then check the day, the time grid alignment and the agenda. Try Next Week and Today again.
- In [[campus-map]], open a building with many rows. Verify the marker and Walking Directions are reachable when the card moves. Scroll inside the card at large sizes.
- Check the Events list and [[full-story]] in both languages. Use `xcrun simctl ui <UDID> content_size accessibility-extra-extra-extra-large` for the largest text and restore the previous size afterwards. Check the system navigation controls as well as the content.
- On 2026-12-29 the Duo outer display was checked in Simulator. Fixed-size SwiftUI containers exercised a 669 × 820 week and event list and a 951 × 560 map. Switching live between displays, sensor rotation and physical hardware remain to be verified.

## Regular iPhone regression checks

Run the suite with iPhone 17e and iPhone 18 Pro Max destinations. In [[academic-planning]] open Weekly Schedule in More, check that the agenda is below the date controls, then tap Next Week and Today. The date must return to the current campus day. Check that the [[campus-map]] still opens and that Events opens a detail view with a back button. Repeat with large Dynamic Type. On 2026-12-29 both simulator suites passed (148 each on iOS 27.3). The 17e passed the English navigation checks and the large-text event list inspection. The Pro Max showed the Chinese welcome and week controls. Physical rotation and iOS 26 still need separate verification.
