# Request to read whole stories in the app

> 先做 issue 里的 App 内阅读全文功能

(Build the "read the full text in the app" feature from the issue first.)

The item in issue 8: "Read stories in the app: show the full text when a feed provides it, translate it on the device, and translate the titles in a list in one go."

> 同时更新readme的演示图片

(Update the demo pictures in the README at the same time.)

## Probe of the article pages, 2026-12-26

Only The Diamondback's feed carries whole stories. Every built-in site marks the story in its article pages:

| Site | Element that holds the story | Also inside it |
|---|---|---|
| dbknews.com | `div.post-content` | nothing else |
| today.umd.edu | `#umd-editorial-article-content` | date and byline list, photo captions, topics |
| umterps.com | `#storyPageContentBody`, or `div.c-story-blocks__wrapper` for features | embedded posts |
| cs.umd.edu | `div.field-name-body` | nothing else |
| eng.umd.edu | `#newsstory` | tags, publish date, related stories |

The text stored until now took every `<p>` of 40 characters or more. It lost lists and subheadings (a game preview on umterps.com is almost all list items) and kept footers on cs.umd.edu.

A Maryland Athletics item can link to a YouTube video, which has no story text.

Translating in the simulator shows "Translation is not supported on simulated devices. To test this feature, run your code on a real device."
