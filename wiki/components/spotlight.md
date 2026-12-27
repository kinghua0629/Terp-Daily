---
type: component
tags: [search, spotlight]
updated: 2026-12-27
sources: [raw/2026-12-27-remaining-goals-request.md]
---
# Spotlight

Stories and events can be found in the iPhone's own search. Code: `UMDEvents/Background/SpotlightIndex.swift`. Nothing leaves the device.

- **What**: what the app's Search finds, so enabled sources plus bookmarks, without cancelled events. Both the original and the translated title match ([[translation]]).
- **When**: after a refresh and when sources change. The whole set is replaced if it differs from last time. The fingerprint is stored in the index itself, not in UserDefaults: a new iPhone restores the settings but not the index, and would otherwise never fill it.
- **Expiry**: events leave when they end, even if the app isn't opened.
- A result opens the story by its article ID, like a notification ([[notifications]]).

Checked in the simulator: a search for "Radford" listed the news story and the game below the web results, typing a headline made it the top hit, and tapping it opened the story with the app closed before.
