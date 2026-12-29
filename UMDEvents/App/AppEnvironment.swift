import Foundation
import Observation
import SwiftData

/// App-wide services and refresh state.
@Observable @MainActor
final class AppEnvironment {
    static let shared = AppEnvironment()

    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored private let pipeline: RefreshPipeline

    private(set) var isRefreshing = false
    private(set) var lastRefresh: Date?
    private(set) var lastFailures: [String: String] = [:]
    /// Exam times and registration deadlines in use. Screens that show them read this to stay current.
    private(set) var registrarDates = RegistrarDates.current
    /// Pending deep link from a tapped notification.
    var pendingArticleID: String?
    /// Building Siri was asked to show on the campus map.
    var pendingBuildingID: String?
    /// A deadline reminder was tapped.
    var pendingDeadlines = false
    /// A screen the Control Center button or a shortcut asked for.
    var pendingScreen: CampusScreen?

    private init() {
        do {
            container = try ModelContainer(for: Article.self, configurations: ModelConfiguration(groupContainer: .none))
        } catch {
            print("Persistent store failed (\(error)); falling back to in-memory store")
            container = try! ModelContainer(for: Article.self,
                                            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        pipeline = RefreshPipeline(modelContainer: container)
    }

    var isStale: Bool {
        guard let lastRefresh else { return true }
        return Date().timeIntervalSince(lastRefresh) > 15 * 60
    }

    func refresh(summarizeLimit: Int) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let settings = AppSettings.shared
        let needsWeather = settings.showsDailyBrief && settings.campusWeather?.isFresh() != true
        async let datesChecked: Void = RegistrarDates.update()
        async let weatherChecked: CampusWeather? = needsWeather ? await CampusWeather.fetch() : nil
        let report = await pipeline.refresh(
            sources: settings.enabledSources,
            knownSourceIDs: settings.knownSourceIDs,
            notifyCategories: settings.notifyCategories,
            notifySavedChanges: settings.notifySavedChanges,
            notifyAlerts: settings.notifySafetyAlerts,
            savedSearches: settings.savedSearches,
            notifySavedSearches: settings.notifySavedSearches,
            disabledSourceIDs: settings.disabledSourceIDs,
            schedule: CalendarAccess.schedule(),
            summarizeLimit: summarizeLimit)
        settings.knownSourceIDs.formUnion(report.succeededSourceIDs)
        if let evaluated = report.updatedSavedSearches {
            settings.savedSearches = SavedSearchMatcher.mergeSeenIDs(
                current: settings.savedSearches, evaluated: evaluated)
        }
        lastFailures = report.failures
        lastRefresh = .now
        WidgetPublisher.publish(container: container, sources: settings.enabledSources)
        await SpotlightIndex.update(container: container, sources: settings.enabledSources)
        await datesChecked
        if let weather = await weatherChecked { settings.campusWeather = weather }
        if registrarDates != RegistrarDates.current { registrarDates = RegistrarDates.current }
        await syncReminders()
    }

    func toggleSaved(_ article: Article) {
        article.isSaved.toggle()
        // Save now: reminders and the refresh pipeline read from the store.
        try? container.mainContext.save()
        if article.eventStart != nil { Task { await syncReminders() } }
    }

    /// Call after anything that moves a class, exam or saved event. Also brings the class widget up to date.
    func syncReminders(allowLiveActivityStart: Bool = false) async {
        let settings = AppSettings.shared
        WidgetPublisher.publishClasses(settings: settings)
        await ClassLiveActivityManager.sync(settings: settings, allowStart: allowLiveActivityStart)
        await EventReminders.sync(
            container: container, lead: settings.eventReminderLead,
            exams: FinalExam.all(for: settings.classes, corrections: settings.examCorrections), examLead: settings.examReminderLead,
            deadlines: RegistrationDeadline.all.filter { settings.reminds($0.kind) }, deadlineLead: settings.deadlineLead)
    }

    private(set) var isWritingBrief = false
    /// Failures today, so a brief that can't be written isn't tried all day.
    @ObservationIgnored private var briefFailures: [String: Int] = [:]

    /// Refreshes weather and writes the day's AI brief when available. Only runs with the app open.
    func updateBrief(force: Bool = false, now: Date = .now) async {
        let settings = AppSettings.shared
        guard settings.showsDailyBrief else { return }
        if force || settings.campusWeather?.isFresh(at: now) != true {
            if let weather = await CampusWeather.fetch(now: now) {
                settings.campusWeather = weather
            }
        }
        let day = AcademicTerm.day(now), language = Summarizer.outputLocale.identifier
        guard Summarizer.isAvailable, !isWritingBrief else { return }
        if !force {
            guard settings.dailyBrief?.day != day || settings.dailyBrief?.language != language, briefFailures[day, default: 0] < 2
            else { return }
        }
        let enabled = Set(settings.enabledSources.map(\.id))
        let articles = ((try? ModelContext(container).fetch(FetchDescriptor<Article>())) ?? [])
            .filter { enabled.contains($0.sourceID) && settings.interests.contains($0.category) }
        let items = DailyBrief.items(from: articles, now: now)
        guard items.count >= DailyBrief.minimumItems else { return }
        isWritingBrief = true
        defer { isWritingBrief = false }
        do {
            let points = try await Summarizer.shared.brief(items)
            guard !points.isEmpty else { return briefFailures[day, default: 0] += 1 }
            settings.dailyBrief = DailyBrief(day: day, language: language, points: points)
        } catch {
            if !Summarizer.isTemporary(error) { briefFailures[day, default: 0] += 1 }
        }
    }

    /// Gets the whole story for the article currently on screen, if it isn't stored yet.
    func loadFullText(_ article: Article) async {
        guard article.needsFullText, let url = article.link else { return }
        let result = await ArticleTextExtractor.load(url)
        if case .retryLater = result, article.enriched { return }
        article.finishEnrichment(result)
        try? container.mainContext.save()
    }

    /// On-demand summary for the article currently on screen.
    func summarize(_ article: Article) async {
        guard Summarizer.isAvailable, !article.hasAISummary, !article.isSafetyAlert else { return }
        if !article.enriched {
            await article.enrich()
            guard article.enriched else { return }
        }
        do {
            let summary = try await Summarizer.shared.summarize(title: article.title, text: article.textForSummary)
            article.apply(summary: summary, language: Summarizer.outputLocale.identifier)
        } catch {
            // Leaving the screen cancels the request; that isn't a failed attempt.
            if !Summarizer.isTemporary(error), !Task.isCancelled { article.summaryAttempts += 1 }
        }
        try? container.mainContext.save()
    }

    func deleteArticles(fromSource sourceID: String) {
        try? container.mainContext.delete(model: Article.self, where: #Predicate { $0.sourceID == sourceID })
        try? container.mainContext.save()
        Task { await syncReminders() }
    }
}
