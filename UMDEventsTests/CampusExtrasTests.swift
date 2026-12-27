import CoreSpotlight
import Foundation
import Testing

@testable import UMDEvents

/// The class widget, Spotlight, away games, library hours and the daily brief.
@MainActor
struct CampusExtrasTests {
    /// Fri 2026-12-25 13:00 in College Park
    private let now = Date(timeIntervalSince1970: 1_798_221_600)

    private func campus(_ text: String) throws -> Date { try #require(ICalParser.parseDate(text, params: [:])) }

    private func article(
        _ id: String, source: String = "maryland-today", category: FeedCategory = .news, hours: Double = -2, summary: String = ""
    ) -> Article {
        let date = now.addingTimeInterval(hours * 3600)
        let source = FeedSource(id: source, name: source, url: URL(string: "https://example.edu")!, kind: .rss, category: category)
        let isEvent = category == .events
        return Article(
            item: FetchedItem(
                sourceID: source.id, guid: id, title: id, published: isEvent ? nil : date, summary: summary,
                eventStart: isEvent ? date : nil, eventEnd: isEvent ? date.addingTimeInterval(3600) : nil),
            source: source, now: now)
    }

    // MARK: Class widget

    private let section = ClassSection(
        course: "CMSC132", number: "0101", term: "202701", instructors: [],
        meetings: [.init(weekdays: [2, 4, 6], start: 660, end: 710, place: "IRB 0324")])

    @Test func widgetFollowsClassesAndExams() throws {
        let agenda = WidgetPublisher.agenda(classes: [section], corrections: [:], now: try campus("20270501T120000"))
        #expect(agenda.items.last?.isExam == true && agenda.items.filter(\.isExam).count == 1)
        let first = try #require(agenda.items.first)
        #expect(try first.start == campus("20270503T110000"))
        #expect(first.place == "IRB 0324" && first.buildingID != nil)
        // In progress until it ends, then the next one.
        #expect(try agenda.coming(at: campus("20270503T113000")).first == first)
        #expect(try agenda.coming(at: campus("20270503T115000")).first == agenda.items[1])
        let changes = try agenda.changes(from: campus("20270502T120000"))
        #expect(try changes.prefix(4) == [campus("20270502T120000"), campus("20270503"), campus("20270503T110000"), campus("20270503T115000")])
        #expect(agenda.changes(from: .distantFuture) == [.distantFuture])
        #expect(try JSONDecoder().decode(ClassAgenda.self, from: JSONEncoder().encode(agenda)) == agenda)
    }

    @Test func widgetOpensTheBuilding() throws {
        let url = try #require(ClassAgenda.url(buildingID: "432"))
        #expect(ClassAgenda.buildingID(from: url) == "432")
        #expect(CampusSnapshot.articleID(from: url) == nil)
        #expect(ClassAgenda.buildingID(from: URL(string: "umdevents://article?id=432")!) == nil)
    }

    // MARK: Spotlight

    @Test func spotlightHoldsWhatSearchFinds() throws {
        let saved = article("saved", source: "old"), hidden = article("hidden", source: "old")
        saved.isSaved = true
        let cancelled = article("cancelled", source: "e", category: .events, hours: 3)
        cancelled.isCancelled = true
        let event = article("event", source: "e", category: .events, hours: 3)
        let items = SpotlightIndex.items(for: [saved, hidden, cancelled, event, article("news")], enabled: ["maryland-today", "e"])
        #expect(items.map(\.uniqueIdentifier) == ["old|saved", "e|event", "maryland-today|news"])
        #expect(items[1].expirationDate == event.eventEnd)
        #expect(items[2].expirationDate == .distantFuture)
        #expect(items[2].attributeSet.title == "news")
    }

    // MARK: Away games

    @Test func awayGamesHaveTheirOwnSource() throws {
        let ics = """
            BEGIN:VEVENT
            UID:home
            DTSTART:20270102T230000Z
            LOCATION:College Park\\, MD, XFINITY Center
            SUMMARY:Maryland Men's Basketball vs UCLA
            END:VEVENT
            BEGIN:VEVENT
            UID:away
            DTSTART:20270103T230000Z
            LOCATION:Iowa City\\, IA
            SUMMARY:Maryland Wrestling at Iowa
            END:VEVENT
            BEGIN:VEVENT
            UID:unknown
            DTSTART:20270104T230000Z
            SUMMARY:Maryland Softball vs Penn State
            END:VEVENT
            """
        func games(_ id: String) -> [FetchedItem] {
            CampusFeeds.adjust(ICalParser.parse(ics, sourceID: id, now: now), sourceID: id, now: now)
        }
        #expect(games(CampusFeeds.gamesID).map(\.guid) == ["home"])
        #expect(games(CampusFeeds.awayGamesID).map(\.guid) == ["away"])
        #expect(games(CampusFeeds.awayGamesID).first?.location == "Iowa City, IA")
        #expect(EventPlanning.mapURL(location: "Iowa City, IA", onCampus: false)?.absoluteString.contains("College") == false)
    }

    @Test func awayGamesAreNotCampusEvents() {
        let game = article("game", source: CampusFeeds.awayGamesID, category: .events, hours: 2)
        #expect(TodayPlan(articles: [game], schedule: nil, now: now).suggestions.isEmpty)
        #expect(CampusAnswers.events([game], day: .today, disabled: [], now: now).rows.isEmpty)
        let schedule = Schedule(window: now.addingTimeInterval(-86_400)..<now.addingTimeInterval(86_400), blocks: [])
        #expect(!FeedFilters(fitsSchedule: true).matches(game, searchText: "", now: now, schedule: schedule))
        #expect(FeedFilters().matches(game, searchText: "", now: now, schedule: schedule))
    }

    @Test func awayGamesStartOffOnce() throws {
        let suite = "away-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["umterps"], forKey: "disabledSourceIDs")
        let settings = AppSettings(defaults: defaults)
        #expect(settings.disabledSourceIDs == ["umterps", CampusFeeds.awayGamesID])
        let source = try #require(DefaultSources.all.first { $0.id == CampusFeeds.awayGamesID })
        settings.setEnabled(source, true)
        #expect(AppSettings(defaults: defaults).isEnabled(source))
    }

    // MARK: Library hours

    @Test func readsLibraryHours() throws {
        let html = """
            <section aria-label="Library hours for December 27, 2026" class="branch-hours"><dl>
            <div><dt class="utility-location">McKeldin (MAIN)*<span class="visually-hidden">(Campus ID required 11pm–8am.)</span></dt>
            <dd class="utility-hours"><!-- hours -->
              8am – 11pm
            </dd></div>
            <div><dt>Hornbake</dt><dd>Closed</dd></div>
            <div><dt>Special Collections in Hornbake</dt><dd>Closed</dd></div>
            <div><dt>Shady Grove</dt><dd><a href="/x">Visit site for hours</a></dd></div>
            </dl></section><dl><dt>STEM</dt><dd>not part of it</dd></dl>
            """
        let hours = try #require(LibraryHours.parse(html))
        #expect(hours.day == "2026-12-27")
        #expect(hours.entries.map(\.library) == ["McKeldin", "Hornbake", "Special Collections in Hornbake"])
        let mckeldin = try #require(CampusBuilding.all.first { $0.code == "MCK" }), hornbake = try #require(CampusBuilding.all.first { $0.code == "HBK" })
        #expect(hours.entries(in: mckeldin).map(\.hours) == ["8am – 11pm"])
        #expect(hours.entries(in: hornbake).count == 2)
        #expect(CampusBuilding.all.filter(LibraryHours.hasLibrary).count == 6)
        #expect(LibraryHours.parse("<html></html>") == nil)
    }

    // MARK: Daily brief

    @Test func briefUsesRecentNewsAndTodaysEvents() {
        let alert = article("alert", source: CampusFeeds.alertsID)
        let items = DailyBrief.items(from: [
            article("old", hours: -72), article("news", summary: "A new hall opens."), alert,
            article("tonight", source: "e", category: .events, hours: 4), article("tomorrow", source: "e", category: .events, hours: 20),
            article("over", source: "e", category: .events, hours: -2), article("game", source: CampusFeeds.awayGamesID, category: .events, hours: 4),
        ], now: now)
        #expect(items.map(\.text) == ["[News] news: A new hall opens.", "[Event today] tonight"])
    }

    @Test func briefOnlyKeepsSentencesAboutRealItems() {
        let items = ["a", "b"].map { DailyBrief.Item(articleID: $0, text: $0) }
        let draft = BriefDraft(points: [
            .init(item: 2, sentence: " Second. "), .init(item: 0, sentence: "None."), .init(item: 3, sentence: "None."),
            .init(item: 2, sentence: "Again."), .init(item: 1, sentence: " "),
        ])
        #expect(DailyBrief.points(from: draft, items: items) == [.init(articleID: "b", text: "Second.")])
    }

    @Test func briefIsKept() throws {
        let suite = "brief-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        #expect(settings.dailyBrief == nil && settings.showsDailyBrief)
        settings.dailyBrief = DailyBrief(day: "2026-12-25", language: "en", points: [.init(articleID: "a", text: "b")])
        settings.showsDailyBrief = false
        #expect(AppSettings(defaults: defaults).dailyBrief == settings.dailyBrief)
        #expect(!AppSettings(defaults: defaults).showsDailyBrief)
    }
}
