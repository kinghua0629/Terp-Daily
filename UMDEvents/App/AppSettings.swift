import Foundation
import Observation

@Observable @MainActor
final class AppSettings {
    static let shared = AppSettings()

    private enum Keys {
        static let disabled = "disabledSourceIDs"
        static let custom = "customSources"
        static let notify = "notifyCategories"
        static let interval = "refreshInterval"
        static let known = "knownSourceIDs"
        static let reminder = "eventReminderLead"
        static let examReminder = "examReminderLead"
        static let deadlineReminder = "deadlineReminderLead"
        static let deadlineChoices = "deadlineChoices"
        static let changes = "notifySavedChanges"
        static let alerts = "notifySafetyAlerts"
        static let gpa = "gpaPlan"
        static let classes = "classSections"
        static let examCorrections = "examCorrections"
        static let originalTitles = "showsOriginalTitles"
        static let offered = "offeredSourceIDs"
        static let brief = "dailyBrief"
        static let showsBrief = "showsDailyBrief"
        static let weather = "campusWeather"
        static let liveActivities = "liveActivitiesEnabled"
        static let savedSearches = "savedSearches"
        static let notifySavedSearches = "notifySavedSearches"
    }

    var hasCompletedWelcome: Bool {
        didSet { defaults.set(hasCompletedWelcome, forKey: "hasCompletedWelcome") }
    }

    var interests: Set<FeedCategory> {
        didSet { defaults.set(interests.map(\.rawValue), forKey: "interests") }
    }

    private let defaults: UserDefaults

    var disabledSourceIDs: Set<String> {
        didSet { defaults.set(Array(disabledSourceIDs), forKey: Keys.disabled) }
    }

    var customSources: [FeedSource] {
        didSet { defaults.set(try? JSONEncoder().encode(customSources), forKey: Keys.custom) }
    }

    var notifyCategories: Set<FeedCategory> {
        didSet { defaults.set(notifyCategories.map(\.rawValue), forKey: Keys.notify) }
    }

    var refreshInterval: TimeInterval {
        didSet { defaults.set(refreshInterval, forKey: Keys.interval) }
    }

    /// Seconds before a bookmarked event starts; 0 turns reminders off.
    var eventReminderLead: TimeInterval {
        didSet { defaults.set(eventReminderLead, forKey: Keys.reminder) }
    }

    /// Seconds before a final exam, on top of the reminder an hour before; 0 turns both off.
    var examReminderLead: TimeInterval {
        didSet { defaults.set(examReminderLead, forKey: Keys.examReminder) }
    }

    /// Seconds before a registration deadline; 0 turns reminders off. Nil until the user picks.
    var deadlineReminderLead: TimeInterval? {
        didSet { defaults.set(deadlineReminderLead, forKey: Keys.deadlineReminder) }
    }

    /// Until the user picks, only people who added classes for a term with deadlines are reminded.
    var deadlineLead: TimeInterval {
        if let deadlineReminderLead { return deadlineReminderLead }
        let terms = Set(RegistrationDeadline.all.map(\.term))
        return classes.contains { terms.contains($0.term) } ? ReminderDays.day.rawValue : 0
    }

    /// Deadline kinds the user switched on or off.
    var deadlineChoices: [String: Bool] {
        didSet { defaults.set(deadlineChoices, forKey: Keys.deadlineChoices) }
    }

    func reminds(_ kind: RegistrationDeadline.Kind) -> Bool { deadlineChoices[kind.key] ?? kind.remindsByDefault }

    /// Notify when a bookmarked event is moved or cancelled.
    var notifySavedChanges: Bool {
        didSet { defaults.set(notifySavedChanges, forKey: Keys.changes) }
    }

    var notifySafetyAlerts: Bool {
        didSet { defaults.set(notifySafetyAlerts, forKey: Keys.alerts) }
    }

    var gpaPlan: GPAPlan {
        didSet { defaults.set(try? JSONEncoder().encode(gpaPlan), forKey: Keys.gpa) }
    }

    /// The user's class sections. Kept on the device.
    var classes: [ClassSection] {
        didSet {
            defaults.set(try? JSONEncoder().encode(classes), forKey: Keys.classes)
            let ids = Set(classes.map(\.id))
            if examCorrections.keys.contains(where: { !ids.contains($0) }) {
                examCorrections = examCorrections.filter { ids.contains($0.key) }
            }
        }
    }

    /// Exam details the user entered, by section ID.
    var examCorrections: [String: ExamCorrection] {
        didSet { defaults.set(try? JSONEncoder().encode(examCorrections), forKey: Keys.examCorrections) }
    }

    /// Today's or the last written brief.
    var dailyBrief: DailyBrief? {
        didSet { defaults.set(try? JSONEncoder().encode(dailyBrief), forKey: Keys.brief) }
    }

    var showsDailyBrief: Bool {
        didSet { defaults.set(showsDailyBrief, forKey: Keys.showsBrief) }
    }

    /// Cached College Park weather for the morning brief.
    var campusWeather: CampusWeather? {
        didSet { defaults.set(try? JSONEncoder().encode(campusWeather), forKey: Keys.weather) }
    }

    /// Opt-in Live Activity on Lock Screen and Dynamic Island during campus classes.
    var liveActivitiesEnabled: Bool {
        didSet { defaults.set(liveActivitiesEnabled, forKey: Keys.liveActivities) }
    }

    /// Saved queries and filters with optional refresh alerts.
    var savedSearches: [SavedSearch] {
        didSet { defaults.set(try? JSONEncoder().encode(savedSearches), forKey: Keys.savedSearches) }
    }

    /// Master notification preference for saved search alerts.
    var notifySavedSearches: Bool {
        didSet { defaults.set(notifySavedSearches, forKey: Keys.notifySavedSearches) }
    }

    /// Lists show original titles even where there is a translation.
    var showsOriginalTitles: Bool {
        didSet { defaults.set(showsOriginalTitles, forKey: Keys.originalTitles) }
    }

    /// The same choice for code outside the main actor, such as notifications and widgets.
    nonisolated static var prefersOriginalTitles: Bool { UserDefaults.standard.bool(forKey: "showsOriginalTitles") }

    /// Sources fetched successfully at least once (their backlog is never notified).
    var knownSourceIDs: Set<String> {
        didSet { defaults.set(Array(knownSourceIDs), forKey: Keys.known) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        gpaPlan = defaults.data(forKey: Keys.gpa).flatMap { try? JSONDecoder().decode(GPAPlan.self, from: $0) }
            ?? GPAPlan(courses: [.init()])
        hasCompletedWelcome = defaults.bool(forKey: "hasCompletedWelcome")
        interests = defaults.stringArray(forKey: "interests")
            .map { Set($0.compactMap(FeedCategory.init(rawValue:))) } ?? Set(FeedCategory.allCases)
        // An optional source starts off, once. After that the user's choice counts.
        let offered = Set(defaults.stringArray(forKey: Keys.offered) ?? [])
        let disabled = Set(defaults.stringArray(forKey: Keys.disabled) ?? []).union(DefaultSources.optional.subtracting(offered))
        disabledSourceIDs = disabled
        if !DefaultSources.optional.isSubset(of: offered) {
            defaults.set(Array(disabled), forKey: Keys.disabled)
            defaults.set(Array(offered.union(DefaultSources.optional)), forKey: Keys.offered)
        }
        dailyBrief = defaults.data(forKey: Keys.brief).flatMap { try? JSONDecoder().decode(DailyBrief.self, from: $0) }
        showsDailyBrief = defaults.object(forKey: Keys.showsBrief) == nil || defaults.bool(forKey: Keys.showsBrief)
        campusWeather = defaults.data(forKey: Keys.weather).flatMap { try? JSONDecoder().decode(CampusWeather.self, from: $0) }
        liveActivitiesEnabled = defaults.bool(forKey: Keys.liveActivities)
        savedSearches = defaults.data(forKey: Keys.savedSearches)
            .flatMap { try? JSONDecoder().decode([SavedSearch].self, from: $0) } ?? []
        notifySavedSearches = defaults.object(forKey: Keys.notifySavedSearches) == nil
            || defaults.bool(forKey: Keys.notifySavedSearches)
        let storedSources = defaults.data(forKey: Keys.custom)
            .flatMap { try? JSONDecoder().decode([FeedSource].self, from: $0) } ?? []
        // Keep existing IDs and bookmarks when upgrading old HTTP subscriptions.
        let upgradedSources = storedSources.map { source in
            guard source.url.scheme?.lowercased() == "http",
                var parts = URLComponents(url: source.url, resolvingAgainstBaseURL: false) else { return source }
            parts.scheme = "https"
            if parts.port == 80 { parts.port = nil }
            var upgraded = source
            if let url = parts.url { upgraded.url = url }
            return upgraded
        }
        customSources = upgradedSources
        if upgradedSources != storedSources { defaults.set(try? JSONEncoder().encode(upgradedSources), forKey: Keys.custom) }
        notifyCategories = defaults.stringArray(forKey: Keys.notify)
            .map { Set($0.compactMap(FeedCategory.init(rawValue:))) } ?? [.news, .sports, .department]
        let interval = defaults.double(forKey: Keys.interval)
        refreshInterval = interval > 0 ? interval : 3600
        eventReminderLead = defaults.object(forKey: Keys.reminder) == nil ? 1800 : defaults.double(forKey: Keys.reminder)
        examReminderLead = defaults.object(forKey: Keys.examReminder) == nil
            ? ReminderDays.day.rawValue : defaults.double(forKey: Keys.examReminder)
        deadlineReminderLead = defaults.object(forKey: Keys.deadlineReminder) == nil
            ? nil : defaults.double(forKey: Keys.deadlineReminder)
        deadlineChoices = defaults.dictionary(forKey: Keys.deadlineChoices) as? [String: Bool] ?? [:]
        notifySavedChanges = defaults.object(forKey: Keys.changes) == nil || defaults.bool(forKey: Keys.changes)
        notifySafetyAlerts = defaults.object(forKey: Keys.alerts) == nil || defaults.bool(forKey: Keys.alerts)
        classes = defaults.data(forKey: Keys.classes)
            .flatMap { try? JSONDecoder().decode([ClassSection].self, from: $0) } ?? []
        examCorrections = defaults.data(forKey: Keys.examCorrections)
            .flatMap { try? JSONDecoder().decode([String: ExamCorrection].self, from: $0) } ?? [:]
        showsOriginalTitles = defaults.bool(forKey: Keys.originalTitles)
        knownSourceIDs = Set(defaults.stringArray(forKey: Keys.known) ?? [])
    }

    var allSources: [FeedSource] { DefaultSources.all + customSources }
    var enabledSources: [FeedSource] { allSources.filter { !disabledSourceIDs.contains($0.id) } }

    func isEnabled(_ source: FeedSource) -> Bool { isEnabled(id: source.id) }
    func isEnabled(id: String) -> Bool { !disabledSourceIDs.contains(id) }

    /// Adds a section, replacing another section of the same course.
    func addClass(_ section: ClassSection, keepingExam: Bool = false) {
        let old = classes.first { $0.course == section.course && $0.term == section.term }
        let correction = old.flatMap { examCorrections[$0.id] }
        classes = (classes.filter { $0.course != section.course || $0.term != section.term } + [section])
            .sorted { $0.id < $1.id }
        if keepingExam, let correction { examCorrections[section.id] = correction }
    }

    func setEnabled(_ source: FeedSource, _ enabled: Bool) {
        if enabled {
            disabledSourceIDs.remove(source.id)
        } else {
            disabledSourceIDs.insert(source.id)
            // Turning it back on later starts over, without notifying for what was missed.
            knownSourceIDs.remove(source.id)
        }
    }
}
