import Foundation

/// The readable text of a story. It is stored as plain text, one block per line, so search, the AI and
/// translation can use it as is. Subheadings and list items keep a small mark at the start of their line.
enum StoryText {
    struct Block: Equatable, Sendable {
        enum Kind: Sendable { case paragraph, heading, bullet }
        var kind: Kind = .paragraph
        var text: String

        var line: String {
            switch kind {
            case .paragraph: text
            case .heading: headingMark + text
            case .bullet: bulletMark + text
            }
        }
    }

    static let maxLength = 40_000
    private static let headingMark = "## "
    private static let bulletMark = "\u{2022} "

    static func blocks(_ content: String) -> [Block] {
        content.split(whereSeparator: \.isNewline).compactMap { line in
            var block = Block(text: line.trimmingCharacters(in: .whitespaces))
            for (mark, kind) in [(headingMark, Block.Kind.heading), (bulletMark, .bullet)] {
                let bare = mark.trimmingCharacters(in: .whitespaces)
                guard block.text == bare || block.text.hasPrefix(mark) else { continue }
                block = Block(kind: kind, text: block.text.dropFirst(bare.count).trimmingCharacters(in: .whitespaces))
                break
            }
            // Pull quotes are often marked up as headings.
            if block.kind == .heading, block.text.count > 120 || "\"\u{201C}".contains(block.text.prefix(1)) {
                block.kind = .paragraph
            }
            return block.text.isEmpty ? nil : block
        }
    }

    static func join(_ blocks: [Block], separator: String = "\n\n") -> String {
        var text = ""
        for block in blocks {
            let line = block.line
            if text.count + line.count > maxLength { break }
            text += text.isEmpty ? line : separator + line
        }
        return text
    }

    /// The start of the text without marks, for places that show it as a teaser.
    static func teaser(_ content: String, length: Int) -> String {
        String(content.prefix(length)).split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.hasPrefix(headingMark) ? $0.dropFirst(headingMark.count) : $0 }
            .joined(separator: "\n")
    }

    // MARK: - From HTML

    private static let heading = HTMLText.regex(#"<h[2-6]\b[^>]*>(.*?)</h[2-6]>"#)
    private static let listItem = HTMLText.regex(#"<li\b[^>]*>\s*(?:<(?:p|div)\b[^>]*>\s*)?"#)

    /// Text of an HTML fragment that holds nothing but the story, such as a feed's content field.
    static func fromFragment(_ html: String, separator: String = "\n") -> String {
        guard html.contains("<") else { return String(HTMLText.plain(html).prefix(maxLength)) }
        var s = HTMLText.replace(embeds, in: html, with: " ")
        s = HTMLText.replace(boldLine, in: s, with: "<h3>$1</h3>")
        s = HTMLText.replace(heading, in: s, with: "\n\(headingMark)$1\n")
        s = HTMLText.replace(listItem, in: s, with: "\n\(bulletMark)")
        return join(blocks(HTMLText.plain(s)), separator: separator)
    }

    /// Social media embeds and photo captions, which read as noise without their pictures, and page furniture.
    private static let embeds = HTMLText.regex(
        #"<blockquote\b[^>]*class="[^"]*(?:twitter|instagram|tiktok)[^"]*"[^>]*>.*?</blockquote>|<div\b[^>]*slot="caption"[^>]*>.*?</div>|<ul\b[^>]*(?:class="news-tags"|id="umd-editorial-article-meta")[^>]*>.*?</ul>|<section\b[^>]*id="umd-editorial-article-taxonomy"[^>]*>.*?</section>|<p>\s*<span\b[^>]*class="updated-text"[^>]*>.*?</p>|<(aside|nav|form|button|iframe)\b.*?</\1>"#)
    /// Links to other stories, placed after this one inside the same element.
    private static let related = HTMLText.regex(#"<div\b[^>]*(?:id="related-news"|class="story-nav").*"#)
    /// Editors often set subheadings as a paragraph that is bold from start to end.
    private static let boldLine = HTMLText.regex(
        #"<(?:p\b[^>]*>\s*<(?:strong|b)\b|div\b[^>]*class="section-head")[^>]*>\s*(?![A-Z][a-z]+ \d{1,2}, \d{4}\s*<)([^<]{2,89}[^<\s.,:;”])\s*(?:</(?:strong|b)>\s*</p>|</div>)"#)
    private static let block = HTMLText.regex(#"<(p|h[2-6]|li)\b[^>]*>(.*?)</\1>"#)

    /// The element that holds only the story, on the built-in sites and on common publishing systems.
    private static let container = HTMLText.regex(
        #"<(div|section|article)\b[^>]*(?:id="(?:umd-editorial-article-content|storyPageContentBody|newsstory)"|itemprop="articleBody"|class="(?:[^"]*\s)?(?:c-story-blocks__wrapper|field-name-body|post-content|entry-content)(?:\s[^"]*)?")[^>]*>"#)

    /// The whole story from its web page, or nil when the page doesn't say where the story is.
    static func fromPage(_ html: String) -> String? {
        guard let match = HTMLText.matches(container, in: html).first,
              let name = HTMLText.group(match, 1, in: html), let range = Range(match.range, in: html),
              let story = element(name, after: HTMLText.withoutHidden(String(html[range.upperBound...]))) else { return nil }
        var scope = HTMLText.replace(embeds, in: story, with: " ")
        scope = HTMLText.replace(related, in: scope, with: "")
        scope = HTMLText.replace(boldLine, in: scope, with: "<h3>$1</h3>")
        let found = HTMLText.matches(block, in: scope).flatMap { m -> [Block] in
            guard let tag = HTMLText.group(m, 1, in: scope)?.lowercased(),
                  let inner = HTMLText.group(m, 2, in: scope) else { return [] }
            let text = HTMLText.plain(inner)
            if tag == "p" { return blocks(text) }
            let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
            return line.isEmpty ? [] : [Block(kind: tag == "li" ? .bullet : .heading, text: line)]
        }
        let everything = HTMLText.plain(scope)
        guard !everything.isEmpty else { return nil }
        // Some pages put text straight into divs. Losing half the story is worse than keeping a stray label.
        if found.reduce(0, { $0 + $1.text.count }) * 10 < everything.count * 6 {
            return fromFragment(scope, separator: "\n\n")
        }
        return join(found)
    }

    /// Everything up to the tag that closes an element whose opening tag was just read.
    private static func element(_ name: String, after html: String) -> String? {
        var depth = 1
        for match in HTMLText.matches(HTMLText.regex("<(/?)\(name)\\b[^>]*>"), in: html) {
            depth += HTMLText.group(match, 1, in: html) == "/" ? -1 : 1
            if depth == 0, let range = Range(match.range, in: html) { return String(html[..<range.lowerBound]) }
        }
        return nil
    }

    /// Whether a feed's text stops early to send readers to its website.
    static func looksCutOff(_ content: String) -> Bool {
        let end = content.suffix(60).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return ["\u{2026}", "...", "[\u{2026}]", "[...]", "read more", "continue reading"].contains { end.hasSuffix($0) }
    }
}
