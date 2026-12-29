---
type: component
tags: [component, swiftui, ui]
updated: 2026-12-29
sources: [raw/2026-12-28-academic-planning.md, raw/2026-12-29-iphone-duo.md, raw/2026-12-29-iphone-regression.md, raw/2026-12-29-version-1-4-0-request.md]
---
# UI

- `ContentView`: native `TabView`, ordered All, News, Search, Events, More. Search is a regular third tab so the system can display it centrally, rather than pinning a search-role tab to the trailing edge. More includes [[academic-planning]], Sports, Departments, [[registration-deadlines]] and the [[campus-map]]. Each tab keeps its own `NavigationStack` and path. No custom bottom navigation is drawn. Settings remains a toolbar gear. See [[bottom-tab-navigation]].
- `FeedListView`: `@Query` per category. "All" includes events and follows saved interests; global search includes all downloaded categories regardless of interests; Events is sorted by `eventStart` ascending; the rest by
  `published` descending. All and global search mix past news with coming events, so they sort by distance from now (`Article.distance`). Disabled sources are hidden everywhere except Saved Only. AI-unavailable banner, empty/loading/no-match states, pull to refresh. Each list retains independent search and filters for source, reading status and time (7/30 days or upcoming events); global search also filters by category. Search matches all whitespace-separated terms across original/translated titles, summaries, body, source and location.
- [[today]] sits at the top of All (showing a walking transfer hint between consecutive classes when applicable), followed by the Morning Brief ([[daily-brief]]).
- Saved searches (`UMDEvents/Views/SavedSearchesView.swift`) can be created from any active query/filter in `FeedListView`, reopened with live counts from the Search tab or Filters menu, and managed with per-search alert toggles in Settings → Notifications → Saved Searches. `ContentView` passes `CalendarAccess` into the Settings sheet so live Fits My Schedule counts work there too.
- `ArticleRow`: unread dot, source, ✨ when an AI summary exists, relative date (hidden when `dateIsEstimated`),
  `listTitle`, event time/location, 3-line summary, and a photo when there is one ([[story-images]]).
- `ArticleDetailView`: title, [[translation]] button, date or event info, `SummaryCard` (AI or original, key points,
  "Summarizing on device…"), the [[full-story]] under an "Open Original Page" button ("Read Full Article" when there is no text; both open SFSafariViewController), share. Marks the article read and
  summarizes on demand.
- `WelcomeView`: first-run welcome with category interests, Get Started and Explore Everything. Preferences persist in UserDefaults and can be changed in Settings. Notification permission is requested after completion.
- `SettingsView`: editable interests, AI status, per-category notification toggles, refresh interval, test notification, per-source
  toggles, add/delete custom feeds, last refresh and per-source errors.
- The accent color is UMD red `#E21833`. The [app icon](../../UMDEvents/Assets.xcassets/AppIcon.appiconset/AppIcon.png) uses a white calendar page, a red M and gold binding tabs. The asset is an opaque 1024 × 1024 PNG. iOS applies the corner mask. See the [iPhone Home Screen](../images/AppIcon-HomeScreen.jpg).

Event details include calendar draft and alert controls, a link to the [[campus-map]] or Apple Maps for physical locations, and a View Event action. A saved event shows its reminder time; Settings has a Saved Events section. Toggle bookmarks through `AppEnvironment.toggleSaved`, which saves and updates reminders. Saved Only is available from every filter menu. See [[event-planning]] for the Events shortcuts and widget.

## iPhone Duo and resizing

The app delegate keeps ordinary iPhones in portrait. It allows landscape on a display whose shorter edge can fit both panes. SwiftUI measures the available space inside the current navigation stack. The system tab bar can occupy the trailing edge of the Duo display. Using the entire screen width would leave the [[academic-planning]] agenda too little room. The date, selected day, map camera and building selection live above the changing layouts. See [[campus-map]] and [[testing-and-debugging]].

At 600 points of list width, event and news rows can put a landscape photo next to the text. Narrow rows and accessibility sizes prioritize text. Event locations and conflict descriptions wrap. The [[full-story]] column is centered, with a 680-point maximum for its contents. Translation actions stack at larger sizes.


The orientation check in `UMDEvents/App/UMDEventsApp.swift` uses the display’s short edge (610 points minimum). This prevents a regular phone from unlocking rotation based on its long edge. If the window is unavailable during launch, the app starts in portrait. The weekly agenda and building card use the actual window and Dynamic Type size for placement. See `UMDEventsTests/CampusLayoutTests.swift` for size and orientation cases.
