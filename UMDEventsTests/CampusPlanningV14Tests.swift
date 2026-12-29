import Foundation
import SwiftData
import Testing

@testable import UMDEvents

@MainActor
struct CampusPlanningV14Tests {
    private func campusDate(_ day: String, hour: Int, minute: Int = 0) throws -> Date {
        let base = try #require(CampusDay.date(day))
        return try #require(
            AcademicTerm.campusCalendar.date(bySettingHour: hour, minute: minute, second: 0, of: base))
    }

    private func section(
        _ course: String, start: Int, end: Int? = nil, place: String, number: String = "0101"
    ) -> ClassSection {
        ClassSection(
            course: course, number: number, term: "202701", instructors: [],
            meetings: [.init(weekdays: [2, 4, 6], start: start, end: end ?? (start + 50), place: place)])
    }

    private func article(
        id guid: String, title: String, summary: String = "", source: FeedSource,
        published: Date, eventStart: Date? = nil, eventEnd: Date? = nil,
        saved: Bool = false, cancelled: Bool = false
    ) -> Article {
        let item = FetchedItem(
            sourceID: source.id, guid: guid, title: title,
            link: URL(string: "https://example.org/\(guid)"),
            published: published, summary: summary,
            eventStart: eventStart, eventEnd: eventEnd, isCancelled: cancelled)
        let article = Article(item: item, source: source, now: published)
        article.isSaved = saved
        return article
    }

    // MARK: - Walking Time Between Classes

    @Test func walkingTransferSameBuildingTightAndFallback() throws {
        let end1 = try campusDate("2027-02-01", hour: 9, minute: 50)
        let start2 = try campusDate("2027-02-01", hour: 10, minute: 0)

        let same = try #require(
            ClassTransfer.between(
                fromTitle: "CMSC132", fromEnd: end1, fromPlace: "IRB 0324",
                toTitle: "CMSC216", toStart: start2, toPlace: "IRB 1116"))
        #expect(same.route?.isSameBuilding == true)
        #expect(same.walkMinutes == 0)
        #expect(!same.isTight)

        var across = try #require(
            ClassTransfer.between(
                fromTitle: "CMSC132", fromEnd: end1, fromPlace: "IRB 0324",
                toTitle: "BMGT220", toStart: start2, toPlace: "VMH 1202"))
        #expect(across.fromBuilding?.code == "IRB")
        #expect(across.toBuilding?.code == "VMH")
        #expect(across.route == nil)
        // Route unavailable with 10 min gap falls back to gap-only tight flag.
        #expect(across.isTight)
        #expect(across.gapMinutes == 10)

        // Route longer than available gap -> insufficient (tight).
        across.route = WalkRoute(travelTime: 14 * 60, distanceMeters: 1100, isSameBuilding: false)
        #expect(across.tightness == .insufficient)
        #expect(across.isTight)
        #expect(across.walkMinutes == 14)

        // Route within 2 min of gap -> tight.
        across.route = WalkRoute(travelTime: 8 * 60, distanceMeters: 640, isSameBuilding: false)
        #expect(across.tightness == .tight)
        #expect(across.isTight)

        // Route with >= 3 min spare -> comfortable.
        across.route = WalkRoute(travelTime: 5 * 60, distanceMeters: 400, isSameBuilding: false)
        #expect(across.tightness == .comfortable)
        #expect(!across.isTight)

        // Unknown building with >= 15 min gap stays comfortable and shows gap alone.
        let unknown = try #require(
            ClassTransfer.between(
                fromTitle: "CMSC132", fromEnd: end1, fromPlace: "TBA",
                toTitle: "MATH141", toStart: end1.addingTimeInterval(20 * 60), toPlace: "MTH 0101"))
        #expect(!unknown.hasKnownBuildings)
        #expect(unknown.route == nil)
        #expect(!unknown.isTight)
    }

    @Test func consecutiveTransfersAndSectionPreviewCrossBuilding() async throws {
        let day = try campusDate("2027-02-01", hour: 9, minute: 0)
        let first = AcademicWeek.Entry(
            kind: .meeting, title: "CMSC132", start: day, end: day.addingTimeInterval(50 * 60), place: "IRB 0324")
        let deadline = AcademicWeek.Entry(
            kind: .deadline, title: "Add deadline", start: day, end: day, allDay: true)
        let second = AcademicWeek.Entry(
            kind: .meeting, title: "MATH141", start: day.addingTimeInterval(60 * 60),
            end: day.addingTimeInterval(110 * 60), place: "MTH 0101")
        let transfers = ClassTransfer.consecutive(from: [deadline, first, second])
        #expect(transfers.count == 1)
        let transfer = try #require(transfers[1])
        #expect(transfer.fromTitle == "CMSC132")
        #expect(transfer.toTitle == "MATH141")

        let resolved = await ClassTransfer.resolve([transfer]) { from, to in
            #expect(from.code == "IRB")
            #expect(to.code == "MTH")
            return WalkRoute(travelTime: 420, distanceMeters: 520, isSameBuilding: false)
        }
        #expect(resolved.first?.walkMinutes == 7)

        // 20 min gap between IRB and VMH surfaces in crossBuildingTransfers without altering <15 min findings.
        let irb = section("CMSC132", start: 600, place: "IRB 0324")
        let vmh = section("BMGT220", start: 670, place: "VMH 1202")
        let preview = SectionPreview(vmh, classes: [irb], corrections: [:])
        #expect(preview.findings.isEmpty)
        #expect(preview.crossBuildingTransfers.count == 1)
        #expect(preview.crossBuildingTransfers.first?.transfer?.gapMinutes == 20)
    }

    // MARK: - Live Activities

    @Test func liveActivityPlannerAndLifecycleReconciliation() throws {
        let now = try campusDate("2027-02-01", hour: 10, minute: 15)
        let class1 = ClassAgenda.Item(
            title: "CMSC132",
            start: try campusDate("2027-02-01", hour: 10, minute: 0),
            end: try campusDate("2027-02-01", hour: 10, minute: 50),
            place: "IRB 0324",
            buildingID: "432")
        let class2 = ClassAgenda.Item(
            title: "MATH141",
            start: try campusDate("2027-02-01", hour: 11, minute: 0),
            end: try campusDate("2027-02-01", hour: 11, minute: 50),
            place: "MTH 0101",
            buildingID: "084")
        let tomorrow = ClassAgenda.Item(
            title: "ENGL101",
            start: try campusDate("2027-02-02", hour: 9, minute: 0),
            end: try campusDate("2027-02-02", hour: 9, minute: 50),
            place: "TWS 0214",
            buildingID: "145")
        let agenda = ClassAgenda(items: [class1, class2, tomorrow])

        // Mid-class: shows current class, time remaining and next classroom.
        let activePlan = try #require(ClassActivityPlanner.plan(from: agenda, at: now))
        #expect(activePlan.state.currentTitle == "CMSC132")
        #expect(activePlan.state.currentPlace == "IRB 0324")
        #expect(activePlan.state.nextTitle == "MATH141")
        #expect(activePlan.state.nextPlace == "MTH 0101")
        #expect(activePlan.state.buildingID == "084")
        #expect(activePlan.staleDate == class1.end)

        // Opt-out ends any active activity.
        #expect(
            ClassActivityPlanner.reconcile(
                enabled: false, plan: activePlan, activeState: activePlan.state, canStart: true) == .end)
        // Background cannot start a brand new activity, foreground starts it.
        #expect(
            ClassActivityPlanner.reconcile(enabled: true, plan: activePlan, activeState: nil, canStart: false) == .none)
        #expect(
            ClassActivityPlanner.reconcile(enabled: true, plan: activePlan, activeState: nil, canStart: true)
                == .start(activePlan.state, activePlan.staleDate))

        // Schedule change triggers an update.
        var edited = activePlan.state
        edited.nextPlace = "ESJ 1224"
        #expect(
            ClassActivityPlanner.reconcile(enabled: true, plan: activePlan, activeState: edited, canStart: false)
                == .update(activePlan.state, activePlan.staleDate))

        // After today's last class ends, plan becomes nil and running activity ends.
        let evening = try campusDate("2027-02-01", hour: 13, minute: 0)
        #expect(ClassActivityPlanner.plan(from: agenda, at: evening) == nil)
        #expect(
            ClassActivityPlanner.reconcile(enabled: true, plan: nil, activeState: activePlan.state, canStart: true)
                == .end)
    }

    @Test func liveActivityMovesOnWithoutTheApp() throws {
        let agenda = ClassAgenda(items: [
            ClassAgenda.Item(
                title: "CMSC132", start: try campusDate("2027-02-01", hour: 10),
                end: try campusDate("2027-02-01", hour: 10, minute: 50), place: "IRB 0324", buildingID: "432"),
            ClassAgenda.Item(
                title: "MATH141", start: try campusDate("2027-02-01", hour: 11),
                end: try campusDate("2027-02-01", hour: 11, minute: 50), place: "MTH 0101", buildingID: "084"),
        ])
        let state = try #require(
            ClassActivityPlanner.plan(from: agenda, at: try campusDate("2027-02-01", hour: 10, minute: 15))
        ).state
        #expect(state.shown(at: try campusDate("2027-02-01", hour: 10, minute: 30)) == state)

        // The first class is over: the next one leads and no ended class is left on screen.
        let between = state.shown(at: try campusDate("2027-02-01", hour: 10, minute: 50))
        #expect(between.currentTitle == nil && between.currentEnd == nil)
        #expect(between.nextTitle == "MATH141")
        #expect(between.changesAt == (try campusDate("2027-02-01", hour: 11)))

        // The next class has started and becomes the current one.
        let second = state.shown(at: try campusDate("2027-02-01", hour: 11))
        #expect(second.currentTitle == "MATH141")
        #expect(second.currentPlace == "MTH 0101")
        #expect(second.currentEnd == (try campusDate("2027-02-01", hour: 11, minute: 50)))
        #expect(second.nextTitle == nil)

        let over = state.shown(at: try campusDate("2027-02-01", hour: 12))
        #expect(over.currentTitle == nil && over.nextTitle == nil && over.changesAt == nil)
    }

    @Test func liveActivitiesDefaultToOptIn() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        #expect(!settings.liveActivitiesEnabled)
        settings.liveActivitiesEnabled = true
        #expect(AppSettings(defaults: defaults).liveActivitiesEnabled)
    }

    // MARK: - Saved Searches & Keyword Alerts

    @Test func savedSearchMatchesBacklogSuppressionPreferencesAndDeduplication() throws {
        let eventSource = try #require(DefaultSources.all.first { $0.category == .events })
        let now = try campusDate("2027-02-01", hour: 9, minute: 0)
        let schedule = Schedule(
            window: now.addingTimeInterval(-3600)..<now.addingTimeInterval(7 * 86_400),
            blocks: [
                Schedule.Block(
                    start: try campusDate("2027-02-01", hour: 14, minute: 0),
                    end: try campusDate("2027-02-01", hour: 15, minute: 0),
                    title: "CMSC132", url: nil, place: "IRB 0324", kind: .classMeeting)
            ])

        let oldFair = article(
            id: "old", title: "Spring Career Fair", source: eventSource, published: now,
            eventStart: try campusDate("2027-02-01", hour: 11, minute: 0),
            eventEnd: try campusDate("2027-02-01", hour: 12, minute: 0))
        let newFair = article(
            id: "new-fit", title: "Tech Career Fair & Internship Mixer", source: eventSource, published: now,
            eventStart: try campusDate("2027-02-01", hour: 16, minute: 0),
            eventEnd: try campusDate("2027-02-01", hour: 17, minute: 0))
        let conflictingFair = article(
            id: "conflict", title: "Engineering Career Fair", source: eventSource, published: now,
            eventStart: try campusDate("2027-02-01", hour: 14, minute: 30),
            eventEnd: try campusDate("2027-02-01", hour: 15, minute: 30))
        let firstFetchFair = article(
            id: "backlog", title: "First Fetch Career Fair", source: eventSource, published: now,
            eventStart: try campusDate("2027-02-01", hour: 18, minute: 0),
            eventEnd: try campusDate("2027-02-01", hour: 19, minute: 0))

        var filters = FeedFilters()
        filters.fitsSchedule = true
        let search1 = SavedSearch(
            name: "Career Fair", query: "career fair", filters: filters, scope: .events,
            alertsEnabled: true, seenArticleIDs: [oldFair.id])
        let search2 = SavedSearch(
            name: "Internships", query: "internship", filters: filters, scope: .events,
            alertsEnabled: true, seenArticleIDs: [])

        let all = [oldFair, newFair, conflictingFair, firstFetchFair]
        let eval = SavedSearchMatcher.evaluate(
            searches: [search1, search2],
            articles: all,
            initialBacklogIDs: [firstFetchFair.id],
            notifySavedSearches: true,
            disabledSourceIDs: [],
            schedule: schedule,
            now: now)

        // Only newFair should trigger an alert, and ONLY ONCE despite matching both searches.
        #expect(eval.notifications.count == 1)
        #expect(eval.notifications.first?.id == newFair.id)
        #expect(eval.notifications.first?.source.contains("Career Fair") == true)
        #expect(eval.notifications.first?.source.contains("Internships") == true)
        #expect(eval.alertedArticleIDs == [newFair.id])

        // Re-running with updated searches produces zero duplicate notifications.
        let secondEval = SavedSearchMatcher.evaluate(
            searches: eval.updatedSearches,
            articles: all,
            initialBacklogIDs: [],
            notifySavedSearches: true,
            disabledSourceIDs: [],
            schedule: schedule,
            now: now)
        #expect(secondEval.notifications.isEmpty)

        // Respecting global Saved Search Alerts preference = false suppresses alerts but still marks seen IDs.
        let mutedEval = SavedSearchMatcher.evaluate(
            searches: [search1],
            articles: [oldFair, newFair],
            initialBacklogIDs: [],
            notifySavedSearches: false,
            disabledSourceIDs: [],
            schedule: schedule,
            now: now)
        #expect(mutedEval.notifications.isEmpty)
        #expect(mutedEval.updatedSearches.first?.seenArticleIDs.contains(newFair.id) == true)
    }

    @Test func savingASearchFromAllCoversEveryCategory() throws {
        let news = try #require(DefaultSources.all.first { $0.category == .news })
        let events = try #require(DefaultSources.all.first { $0.category == .events })
        let now = try campusDate("2027-02-01", hour: 9)
        let story = article(id: "story", title: "Career fair returns", source: news, published: now)
        // All hides this from someone who only follows news, but the search still matches it.
        let event = article(
            id: "event", title: "Spring Career Fair", source: events, published: now,
            eventStart: try campusDate("2027-02-02", hour: 11), eventEnd: try campusDate("2027-02-02", hour: 12))
        var search = SavedSearch(
            name: "Career Fair", query: "career fair", filters: FeedFilters(), scope: nil, alertsEnabled: true)
        search.seenArticleIDs = search.matchIDs(in: [story, event], now: now)
        #expect(search.seenArticleIDs == [story.id, event.id])

        let evaluation = SavedSearchMatcher.evaluate(
            searches: [search], articles: [story, event], initialBacklogIDs: [], notifySavedSearches: true,
            disabledSourceIDs: [], schedule: nil, now: now)
        #expect(evaluation.notifications.isEmpty)
    }

    @Test func savedSearchRoundTripsAndMergesSeenIDs() throws {
        var filters = FeedFilters()
        filters.freeFoodOnly = true
        filters.fitsSchedule = true
        filters.period = .today
        let saved = SavedSearch(
            name: "Free Pizza", query: "pizza", filters: filters, scope: .events,
            alertsEnabled: true, seenArticleIDs: ["a"])
        let decoded = try JSONDecoder().decode(SavedSearch.self, from: JSONEncoder().encode(saved))
        #expect(decoded == saved)

        var evaluated = saved
        evaluated.seenArticleIDs = ["a", "b"]
        let added = SavedSearch(name: "Other", query: "ai", filters: FeedFilters(), scope: nil)
        let merged = SavedSearchMatcher.mergeSeenIDs(current: [saved, added], evaluated: [evaluated])
        #expect(merged.count == 2)
        #expect(merged[0].seenArticleIDs == ["a", "b"])
        #expect(merged[1].id == added.id)
    }

    // MARK: - Personalized Morning Brief & Weather

    @Test func campusWeatherParsesOpenMeteoJSONAndChecksFreshness() throws {
        let json = """
            {
              "current": { "time": "2026-12-29T11:45", "temperature_2m": 7.6, "weather_code": 61 },
              "daily": {
                "time": ["2026-12-29"],
                "temperature_2m_max": [8.2],
                "temperature_2m_min": [3.3],
                "precipitation_probability_max": [79],
                "weather_code": [61]
              }
            }
            """
        let fetchedAt = try campusDate("2026-12-29", hour: 11, minute: 45)
        let weather = try CampusWeather.parse(Data(json.utf8), fetchedAt: fetchedAt)
        #expect(weather.day == "2026-12-29")
        #expect(weather.currentCelsius == 7.6)
        #expect(weather.highCelsius == 8.2)
        #expect(weather.lowCelsius == 3.3)
        #expect(weather.precipitationChance == 79)
        #expect(weather.symbol == "cloud.rain.fill")
        #expect(weather.isFresh(at: fetchedAt.addingTimeInterval(1800)))
        #expect(!weather.isFresh(at: fetchedAt.addingTimeInterval(4000)))
        #expect(!weather.isForToday(at: try campusDate("2026-12-30", hour: 8)))
    }

    @Test func morningBriefWorksOfflineAndWithoutAppleIntelligence() throws {
        let newsSource = try #require(DefaultSources.all.first { $0.category == .news })
        let eventSource = try #require(DefaultSources.all.first { $0.category == .events })
        let now = try campusDate("2027-02-01", hour: 8, minute: 30)

        let cls = section("CMSC132", start: 600, place: "IRB 0324")
        let savedEvent = article(
            id: "saved-1", title: "Career Workshop", source: eventSource, published: now,
            eventStart: try campusDate("2027-02-01", hour: 15, minute: 0),
            eventEnd: try campusDate("2027-02-01", hour: 16, minute: 0), saved: true)
        let headline = article(
            id: "news-1", title: "New Campus Lab Opens", source: newsSource,
            published: now.addingTimeInterval(-3600))
        let staleWeather = CampusWeather(
            day: "2027-01-31", fetchedAt: now.addingTimeInterval(-86_400),
            currentCelsius: 5, highCelsius: 8, lowCelsius: 1, precipitationChance: 10, weatherCode: 0)

        // Offline & no AI: still includes classes, saved events and local headlines; ignores yesterday's weather.
        let offline = MorningBrief(
            classes: [cls],
            corrections: [:],
            articles: [savedEvent, headline],
            aiBrief: nil,
            weather: staleWeather,
            enabledSourceIDs: [newsSource.id, eventSource.id],
            interests: Set(FeedCategory.allCases),
            now: now)
        #expect(!offline.isEmpty)
        #expect(!offline.usesAI)
        #expect(offline.weather == nil)
        #expect(offline.classes.count == 1)
        #expect(offline.classes.first?.title == "CMSC132")
        #expect(offline.savedEvents.map(\.id) == [savedEvent.id])
        #expect(offline.fallbackHeadlines.map(\.id) == [headline.id])

        // With today's weather and valid AI brief: uses AI points and today's weather.
        let todayWeather = CampusWeather(
            day: "2027-02-01", fetchedAt: now,
            currentCelsius: 6, highCelsius: 10, lowCelsius: 2, precipitationChance: 20, weatherCode: 1)
        let ai = DailyBrief(
            day: "2027-02-01", language: "en",
            points: [DailyBrief.Point(articleID: headline.id, text: "A new lab opened on campus.")])
        let withAI = MorningBrief(
            classes: [cls],
            corrections: [:],
            articles: [savedEvent, headline],
            aiBrief: ai,
            weather: todayWeather,
            enabledSourceIDs: [newsSource.id, eventSource.id],
            interests: Set(FeedCategory.allCases),
            now: now)
        #expect(withAI.usesAI)
        #expect(withAI.weather == todayWeather)
        #expect(withAI.aiPoints.count == 1)
        #expect(withAI.fallbackHeadlines.isEmpty)
    }

    @Test func pipelineRecordsInitialBacklogForFirstFetchSources() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: Article.self, configurations: config)
        let pipeline = RefreshPipeline(modelContainer: container)
        let newsSource = try #require(DefaultSources.all.first { $0.category == .news })
        let now = try campusDate("2027-02-01", hour: 9, minute: 0)

        let firstItem = FetchedItem(
            sourceID: newsSource.id, guid: "backlog-1", title: "Career Fair Announcement",
            link: URL(string: "https://example.org/backlog-1"), published: now, summary: "Details")
        let firstFetch = FetchResult(
            items: [firstItem], succeededSourceIDs: [newsSource.id], failures: [:])
        let firstResult = await pipeline.store(firstFetch, sources: [newsSource], knownSourceIDs: [], now: now)
        #expect(firstResult.initialBacklogIDs == [firstItem.articleID])

        let secondItem = FetchedItem(
            sourceID: newsSource.id, guid: "new-2", title: "Spring Career Fair Update",
            link: URL(string: "https://example.org/new-2"), published: now, summary: "Details")
        let secondFetch = FetchResult(
            items: [firstItem, secondItem], succeededSourceIDs: [newsSource.id], failures: [:])
        let secondResult = await pipeline.store(
            secondFetch, sources: [newsSource], knownSourceIDs: [newsSource.id], now: now)
        #expect(secondResult.initialBacklogIDs.isEmpty)
        #expect(secondResult.newCount == 1)
    }
}
