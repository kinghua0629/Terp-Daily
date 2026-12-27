import Foundation
import Testing
@testable import UMDEvents

struct StoryTextTests {
    private let long = String(repeating: "A sentence of the story. ", count: 30).trimmingCharacters(in: .whitespaces)

    @Test func readsOnlyTheStoryElement() throws {
        let html = """
        <article><h2>Menu</h2><div class="x post-content y"><!-- </div> --><script>"</div>"</script>
        <p>First paragraph.</p><div><h3>A &amp; B</h3><ul><li><p>One</p></li><li>Two<br>more</li></ul></div>
        <figure><figcaption>Photo credit</figcaption></figure><p>Short.</p></div>
        <p>Another story that is long enough to look like a paragraph of this one.</p></article>
        """
        let page = ArticleTextExtractor.extract(html: html)
        #expect(page.isWholeStory)
        #expect(StoryText.blocks(page.body) == [
            .init(text: "First paragraph."), .init(kind: .heading, text: "A & B"),
            .init(kind: .bullet, text: "One"), .init(kind: .bullet, text: "Two more"), .init(text: "Short."),
        ])
    }

    @Test func dropsPageFurniture() throws {
        let html = """
        <div id="newsstory"><ul class="news-tags"><li>award</li></ul><p>The story itself goes here.</p>
        <p><span class="updated-text">Published December 18, 2026</span></p>
        <div class="story-nav"></div><div id="related-news"><h4>Another Story</h4></div></div>
        """
        #expect(StoryText.fromPage(html) == "The story itself goes here.")
        let caption = #"<div id="umd-editorial-article-content"><ul id="umd-editorial-article-meta"><li>By A</li></ul><p>Text.</p><div slot="caption"><p>Name</p></div><section id="umd-editorial-article-taxonomy"><p>Topics</p></section></div>"#
        #expect(StoryText.fromPage(caption) == "Text.")
    }

    @Test func recognizesSubheadings() {
        let html = """
        <p><strong>On to Silicon Valley</strong></p><p><strong>February 1, 2026</strong></p>
        <p><strong>This is a bold sentence.</strong></p><h2>"\u{41} quote set as a heading"</h2><h2></h2><p>Text</p>
        """
        #expect(StoryText.blocks(StoryText.fromFragment(html)).map(\.kind) == [.heading, .paragraph, .paragraph, .paragraph, .paragraph])
    }

    @Test func keepsTextOutsideParagraphs() {
        let html = #"<div class="entry-content"><div>\#(long)</div><p>End.</p></div>"#
        #expect(StoryText.fromPage(html) == long + "\n\nEnd.")
    }

    @Test func pagesWithoutAKnownElementAreNotWhole() {
        #expect(!ArticleTextExtractor.extract(html: "<article><p>\(long)</p></article>").isWholeStory)
        #expect(!ArticleTextExtractor.extract(html: #"<div class="post-content"><p>Never closed</p>"#).isWholeStory)
    }

    @Test func noticesFeedsThatStopEarly() {
        #expect(StoryText.looksCutOff("The first lines [\u{2026}]"))
        #expect(StoryText.looksCutOff("The first lines. Read more\n"))
        #expect(!StoryText.looksCutOff("The end."))
    }

    @Test func teaserHasNoMarks() {
        #expect(StoryText.teaser("## Storylines\n\u{2022} One", length: 400) == "Storylines\n\u{2022} One")
    }

    // MARK: - On the article

    private func article(content: String?, summary: String = "Teaser", event: Bool = false,
                         sourceID: String = "s") -> Article {
        let source = FeedSource(id: sourceID, name: "S", url: URL(string: "https://e.edu")!, kind: .rss, category: .news)
        return Article(item: FetchedItem(sourceID: sourceID, guid: "g", title: "Title", link: URL(string: "https://e.edu/a"),
                                         summary: summary, content: content, eventStart: event ? .now : nil), source: source)
    }

    @Test func offersFullTextForStoriesOnly() {
        #expect(article(content: long).fullText == long)
        #expect(!article(content: long).needsFullText)
        #expect(article(content: nil).fullText == nil)
        #expect(article(content: nil).needsFullText)
        #expect(article(content: long + " [\u{2026}]").needsFullText)
        #expect(article(content: long, event: true).fullText == nil)
        #expect(!article(content: nil, event: true).needsFullText)
        #expect(article(content: long, sourceID: CampusFeeds.alertsID).fullText == nil)
        #expect(!article(content: nil, sourceID: CampusFeeds.alertsID).needsFullText)
    }

    @Test func cleanPageReplacesLongerRoughText() {
        let stored = article(content: long + "\n\nTerms of Service")
        stored.finishEnrichment(.page(ArticlePage(body: long, isWholeStory: true)))
        #expect(stored.content == long)
        stored.finishEnrichment(.page(ArticlePage(body: "Video only", isWholeStory: true)))
        #expect(stored.content == long)
        stored.finishEnrichment(.page(ArticlePage(body: String(long.dropLast(9)))))
        #expect(stored.content == long)
    }

    @Test func remembersThatThePageWasRead() {
        let story = article(content: nil)
        story.finishEnrichment(.retryLater)
        #expect(story.needsFullText)
        story.finishEnrichment(.unavailable)
        #expect(!story.needsFullText)
    }

    // MARK: - Translation

    private func translated(_ article: Article, _ language: String = "zh") -> [String: String] {
        Dictionary(uniqueKeysWithValues: article.untranslated(for: language).map { ($0.key, "T:" + $0.text) })
    }

    @Test func translatesTheWholeStoryAndKeepsItsStructure() {
        let story = article(content: "## Part\n\(long)\n\u{2022} One")
        story.apply(translations: translated(story), of: story.content, language: "zh")
        #expect(story.translatedTitle == "T:Title")
        #expect(story.translatedSummary == "T:Teaser")
        #expect(StoryText.blocks(story.translatedContent ?? "") == [
            .init(kind: .heading, text: "T:Part"), .init(text: "T:" + long), .init(kind: .bullet, text: "T:One"),
        ])
        #expect(story.untranslated(for: "zh").isEmpty)
    }

    @Test func titleFromAListLeavesTheRestToTranslate() {
        let story = article(content: long)
        story.apply(translatedTitle: "T", language: "zh")
        #expect(story.hasTranslation(for: "zh"))
        #expect(story.untranslated(for: "zh").map(\.key) == ["summary", "body.0"])
        story.apply(translations: translated(story), of: story.content, language: "zh")
        #expect(story.translatedTitle == "T")
        // Another language starts over.
        story.apply(translatedTitle: "J", language: "ja")
        #expect(story.translatedSummary == nil && story.translatedContent == nil)
        #expect(story.untranslated(for: "zh").count == 3)
    }

    @Test func textThatChangedMeanwhileIsNotMixedUp() {
        let story = article(content: long)
        let result = translated(story), source = story.content
        story.finishEnrichment(.page(ArticlePage(body: long + "\n\nMore.", isWholeStory: true)))
        story.apply(translations: result, of: source, language: "zh")
        #expect(story.translatedContent == nil)
        #expect(story.untranslated(for: "zh").map(\.key) == ["body.0", "body.1"])
        story.apply(translations: translated(story), of: story.content, language: "zh")
        story.finishEnrichment(.page(ArticlePage(body: long + "\n\nMore. And more.", isWholeStory: true)))
        #expect(story.translatedContent == nil)
        #expect(story.translatedTitle == "T:Title")
    }

    @MainActor @Test func remembersOriginalTitles() throws {
        let defaults = try #require(UserDefaults(suiteName: "StoryTextTests"))
        defer { defaults.removePersistentDomain(forName: "StoryTextTests") }
        #expect(!AppSettings(defaults: defaults).showsOriginalTitles)
        AppSettings(defaults: defaults).showsOriginalTitles = true
        #expect(AppSettings(defaults: defaults).showsOriginalTitles)
    }
}
