import AppIntents
import Foundation

enum EventDay: String, AppEnum {
    case today, tomorrow, weekend

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Day"
    static let caseDisplayRepresentations: [EventDay: DisplayRepresentation] = [
        .today: "Today", .tomorrow: "Tomorrow", .weekend: "This Weekend",
    ]

    var period: FeedFilters.Period {
        switch self {
        case .today: .today
        case .tomorrow: .tomorrow
        case .weekend: .weekend
        }
    }
}

/// What Siri says, plus the rows shown with it.
struct CampusAnswer {
    struct Row: Identifiable {
        let id: String
        let title: String
        let detail: String
        /// False for rows that aren't stories, so there's nothing to open.
        var opensStory = true
    }

    let text: String
    var rows: [Row] = []
}

/// Answers from what is already on the iPhone, so Siri needs no network and nothing is sent anywhere.
@MainActor
enum CampusAnswers {
    private static let spoken = 3
    private static let shown = 5

    static func events(_ articles: [Article], day: EventDay, disabled: Set<String>, now: Date = .now) -> CampusAnswer {
        let found = upcoming(articles, period: day.period, disabled: disabled, now: now)
        guard !found.isEmpty else {
            var text = switch day {
            case .today: String(localized: "There are no more events today.")
            case .tomorrow: String(localized: "There are no events tomorrow.")
            case .weekend: String(localized: "There are no events this weekend.")
            }
            let next = upcoming(articles, period: .upcoming, disabled: disabled, now: now).first
            if let next { text += " " + String(localized: "The next one is \(line(next, now: now)).") }
            return CampusAnswer(text: text, rows: next.map { [row($0, now: now)] } ?? [])
        }
        let count = switch day {
        case .today: String(localized: "Events today: \(found.count).")
        case .tomorrow: String(localized: "Events tomorrow: \(found.count).")
        case .weekend: String(localized: "Events this weekend: \(found.count).")
        }
        return answer(count, found, now: now)
    }

    static func freeFood(_ articles: [Article], disabled: Set<String>, now: Date = .now) -> CampusAnswer {
        let found = upcoming(articles, period: .upcoming, freeFood: true, disabled: disabled, now: now)
        guard !found.isEmpty else {
            return CampusAnswer(text: String(localized: "No upcoming events mention free food."))
        }
        return answer(String(localized: "Upcoming events with free food: \(found.count)."), found, now: now)
    }

    static func news(_ articles: [Article], disabled: Set<String>, now: Date = .now) -> CampusAnswer {
        let found = articles.filter { $0.category == .news && !$0.isSafetyAlert && !disabled.contains($0.sourceID) }
            .sorted { $0.published > $1.published }
        guard !found.isEmpty else {
            return CampusAnswer(text: String(localized: "There is no news yet. Open the app once to load it."))
        }
        let titles = found.prefix(spoken).map(\.listTitle).joined(separator: "; ")
        return CampusAnswer(
            text: String(localized: "Latest campus news: \(titles)."),
            rows: found.prefix(shown).map { article in
                let date = article.dateIsEstimated
                    ? nil : article.published.formatted(.relative(presentation: .named))
                return .init(id: article.id, title: article.listTitle,
                             detail: [article.sourceName, date].compactMap { $0 }.joined(separator: " · "))
            })
    }

    /// The class in progress, or the next one. Also returns its building for the map.
    static func nextClass(_ sections: [ClassSection], now: Date = .now) -> (answer: CampusAnswer, building: CampusBuilding?) {
        guard !sections.isEmpty else {
            return (CampusAnswer(text: String(localized: "You haven’t added any classes. Add them in Settings, under Class Schedule.")), nil)
        }
        // Long enough to reach the next term from a break.
        let window = now..<now.addingTimeInterval(120 * 86_400)
        let next = Schedule.classBlocks(sections, in: window).filter { $0.end > now }.min { $0.start < $1.start }
        guard let next else { return (CampusAnswer(text: String(localized: "You have no upcoming classes.")), nil) }

        let building = next.place.flatMap(CampusBuilding.classroom)
        let place = spokenPlace(next.place ?? "")
        let time: String
        let text: String
        if next.start <= now {
            time = next.end.formatted(.dateTime.hour().minute().onCampus)
            text = place.isEmpty
                ? String(localized: "\(next.title) is in progress until \(time).")
                : String(localized: "\(next.title) is in progress until \(time), in \(place).")
        } else {
            time = moment(next.start, now: now)
            text = place.isEmpty
                ? String(localized: "Your next class is \(next.title), \(time).")
                : String(localized: "Your next class is \(next.title), \(time), in \(place).")
        }
        return (CampusAnswer(text: text), building)
    }

    /// The same plan as the Today section.
    static func beforeNextClass(_ articles: [Article], schedule: Schedule?, disabled: Set<String>, now: Date = .now) -> CampusAnswer {
        let plan = TodayPlan(articles: articles.filter { $0.isSaved || !disabled.contains($0.sourceID) }, schedule: schedule, now: now)
        let lines = plan.suggestions.map { line($0, now: now, onCampus: true) }.joined(separator: "; ")
        let rows = plan.suggestions.map { row($0, now: now, onCampus: true) }
        guard plan.isChecked else {
            let hint = String(localized: "I can’t check what fits until you add your classes in Settings, under Class Schedule.")
            return CampusAnswer(text: rows.isEmpty ? hint : hint + " " + String(localized: "Coming up: \(lines)."), rows: rows)
        }
        guard let deadline = plan.deadline else {
            return CampusAnswer(
                text: rows.isEmpty
                    ? String(localized: "You have nothing else scheduled today, but no campus events fit.")
                    : String(localized: "You have nothing else scheduled today. These events fit: \(lines)."),
                rows: rows)
        }
        let time = moment(deadline.start, now: now)
        return CampusAnswer(
            text: rows.isEmpty
                ? String(localized: "No campus events fit before \(deadline.title) at \(time).")
                : String(localized: "Before \(deadline.title) at \(time), these events fit: \(lines)."),
            rows: rows)
    }

    static func finalExams(_ sections: [ClassSection], corrections: [String: ExamCorrection] = [:], now: Date = .now) -> CampusAnswer {
        guard !sections.isEmpty else {
            return CampusAnswer(text: String(localized: "You haven’t added any classes. Add them in Settings, under Class Schedule."))
        }
        let exams = FinalExam.all(for: sections, corrections: corrections).filter { $0.end > now }
        guard let next = exams.first else {
            return CampusAnswer(text: String(localized: "I don’t have exam times for your classes. Check Testudo."))
        }
        let time = moment(next.start, now: now)
        return CampusAnswer(
            text: next.place.map { String(localized: "Your next final is \(next.course), \(time), in \(spokenPlace($0)). Check Testudo for any changes.") }
                ?? String(localized: "Your next final is \(next.course), \(time). Check Testudo for the room and any changes."),
            rows: exams.prefix(shown).map {
                .init(id: $0.id, title: $0.course,
                      detail: [moment($0.start, now: now), $0.place].compactMap { $0 }.joined(separator: " · "), opensStory: false)
            })
    }

    // MARK: - Pieces

    /// "Brendan Iribe Center 0324" is easier to follow by ear than "IRB 0324".
    private static func spokenPlace(_ place: String) -> String {
        guard let building = CampusBuilding.classroom(place) else { return place }
        let room = place.split(separator: " ").dropFirst().joined(separator: " ")
        return room.isEmpty ? building.name : "\(building.name) \(room)"
    }

    private static func upcoming(_ articles: [Article], period: FeedFilters.Period, freeFood: Bool = false,
                                 disabled: Set<String>, now: Date) -> [Article] {
        var filters = FeedFilters()
        filters.period = period
        filters.freeFoodOnly = freeFood
        return articles.filter { $0.eventStart != nil && !$0.isAwayGame && filters.matches($0, searchText: "", now: now, disabledSourceIDs: disabled) }
            .sorted { ($0.eventStart ?? now, $0.id) < ($1.eventStart ?? now, $1.id) }
    }

    private static func answer(_ count: String, _ events: [Article], now: Date) -> CampusAnswer {
        let lines = events.prefix(spoken).map { line($0, now: now) }.joined(separator: "; ")
        return CampusAnswer(text: count + " " + lines + ".", rows: events.prefix(shown).map { row($0, now: now) })
    }

    private static func line(_ event: Article, now: Date, onCampus: Bool = false) -> String {
        [event.listTitle, when(event, now: now, onCampus: onCampus), event.location].compactMap { $0 }.joined(separator: ", ")
    }

    private static func row(_ event: Article, now: Date, onCampus: Bool = false) -> CampusAnswer.Row {
        .init(id: event.id, title: event.listTitle,
              detail: [when(event, now: now, onCampus: onCampus), event.location].compactMap { $0 }.joined(separator: " · "))
    }

    private static func when(_ event: Article, now: Date, onCampus: Bool) -> String? {
        guard let start = event.eventStart else { return nil }
        return event.isAllDay ? start.formatted(event.eventTimeFormat) : moment(start, now: now, onCampus: onCampus)
    }

    /// Only the time for today, otherwise the day too.
    private static func moment(_ date: Date, now: Date, onCampus: Bool = true) -> String {
        var calendar = Calendar.current
        if onCampus { calendar.timeZone = ICalParser.defaultTimeZone }
        var style = Date.FormatStyle.dateTime.hour().minute()
        if !calendar.isDate(date, inSameDayAs: now) { style = style.weekday(.wide).month().day() }
        if onCampus { style = style.onCampus }
        return date.formatted(style)
    }
}
