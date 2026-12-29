---
type: component
tags: [component, reading, parsing]
updated: 2026-12-29
sources: [raw/2026-12-26-full-story-request.md, raw/2026-12-29-iphone-duo.md]
---
# Full story

A story's whole text shows below its summary, with a button for the original page above it. Safety alerts keep their exact
wording in the summary card, and events have no separate story, so neither gets this section.

- **Where the text comes from.** The feed when it has the whole story ([[diamondback]]), otherwise the article page. `StoryText.fromPage`
  looks for the element that holds only the story, and `isWholeStory` says it found one. Unknown sites (custom feeds) fall back to
  the paragraphs of `<article>` or `<main>`, which can include stray lines.
- **When.** Refreshing already reads many pages ([[refresh-pipeline]]). `Article.fullTextChecked` is false for the rest and for stories stored
  before this feature, so opening one reads its page once (`AppEnvironment.loadFullText`). Offline, it tries again next time.
- **Clean beats long.** A whole-story text replaces a longer stored one, because the old copy may include footers. It must be more than
  half as long, so a page with only a video can't wipe out a feed's text.
- **Format.** `content` stays plain text with one block per line. `## ` marks a subheading and `• ` a list item, so search, the
  [[summarizer]] and [[translation]] use it as is. Embedded posts, captions, tags and related links are dropped.
- Shown from 200 characters, and only when longer than the summary (`Article.fullText`).

Tests: `UMDEventsTests/StoryTextTests.swift`. If a site changes its layout, the story falls back to the rough text; update `container` in
`UMDEvents/Fetching/StoryText.swift`.

The reader keeps a centered column on wide screens. Text can grow vertically and the translation controls stack from XX Large onward. See [[ui]].
