---
type: component
tags: [images, ui, fetching]
updated: 2026-12-29
sources: [raw/2026-12-25-feed-images.md, raw/2026-12-25-images-map-request.md, raw/2026-12-26-beta-3-ideas-request.md, raw/2026-12-29-iphone-duo.md]
---
# Story images

- **Finding them**: `UMDEvents/Fetching/FeedImage.swift` picks an https photo from the feed, the listing or the article page (`og:image`) and stores the address in `Article.imageURL`. [[refresh-pipeline]] fetches the page of a new story whose feed has no photo. Stories already processed before this was added stay without one.
- **Showing them**: `StoryImage` in `UMDEvents/Views/StoryImage.swift`. In a compact list the lead story gets a wide image, other stories can have a small square, the story page the photo in its own shape (at most square). Search results have no large picture, and the largest text sizes hide the squares.
- **Size**: publishers send up to 2 MB for a small square, so `ImageLoader` shrinks photos while decoding. Downloads stay in a 150 MB disk cache that iOS can clear.
- **Missing photos** take no space and are tried again after the next refresh. Low Data Mode skips downloads.
- Photos are hidden from VoiceOver: feeds rarely describe them and the title says what the story is.
- **Event posters** come from TerpLink's RSS, fetched next to its calendar and matched by event number (`FeedImage.addingPosters`). Only the picture is used; the calendar decides everything else. If that request fails or takes over 8 seconds, events arrive without posters and stored ones are kept. 21 of 53 events had one on 2026-12-26.

For the adaptive versions of these rows see [[ui]]. The wide list uses a landscape image beside the article, including the lead story. Compact rows omit the trailing thumbnail below 370 points or above XL text.
