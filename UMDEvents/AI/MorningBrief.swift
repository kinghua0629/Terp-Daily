import Foundation

/// Combines today's classes, saved events, campus headlines and weather into one local brief.
/// Works offline and on devices without Apple Intelligence, enhancing headlines when AI points exist.
@MainActor
struct MorningBrief {
    struct ClassItem: Identifiable, Equatable, Sendable {
        let title: String
        let start: Date
        let end: Date
        let place: String?
        let isExam: Bool
        let buildingID: String?

        var id: String { "\(title)|\(Int(start.timeIntervalSince1970))|\(isExam)" }
    }

    let day: String
    let weather: CampusWeather?
    let classes: [ClassItem]
    let savedEvents: [Article]
    let aiPoints: [DailyBrief.Point]
    let aiArticles: [String: Article]
    let fallbackHeadlines: [Article]

    var usesAI: Bool { !aiPoints.isEmpty }
    var isEmpty: Bool {
        weather == nil && classes.isEmpty && savedEvents.isEmpty && aiPoints.isEmpty && fallbackHeadlines.isEmpty
    }

    /// Next upcoming or in-progress class today, falling back to the first class of the day.
    func highlightedClass(at now: Date) -> ClassItem? {
        classes.first { $0.end > now } ?? classes.first
    }

    init(
        classes sections: [ClassSection],
        corrections: [String: ExamCorrection],
        articles: [Article],
        aiBrief: DailyBrief?,
        weather: CampusWeather?,
        enabledSourceIDs: Set<String>,
        interests: Set<FeedCategory>,
        now: Date = .now
    ) {
        let calendar = AcademicTerm.campusCalendar
        let today = AcademicTerm.day(now)
        day = today
        self.weather = weather?.isForToday(at: now) == true ? weather : nil

        let dayStart = calendar.startOfDay(for: now)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
        let meetings = Schedule.classBlocks(sections, in: dayStart..<dayEnd).map {
            ClassItem(
                title: $0.title,
                start: $0.start,
                end: $0.end,
                place: $0.place.flatMap { $0.isEmpty ? nil : $0 },
                isExam: false,
                buildingID: $0.place.flatMap(CampusBuilding.classroom)?.id)
        }
        let exams = FinalExam.all(for: sections, corrections: corrections)
            .filter { $0.start < dayEnd && $0.end > dayStart }
            .map {
                ClassItem(
                    title: $0.title,
                    start: $0.start,
                    end: $0.end,
                    place: $0.place,
                    isExam: true,
                    buildingID: $0.place.flatMap(CampusBuilding.classroom)?.id)
            }
        classes = (meetings + exams).sorted { ($0.start, $0.title) < ($1.start, $1.title) }

        savedEvents = Array(
            articles.filter { article in
                guard article.isSaved, !article.isCancelled, let start = article.eventStart else { return false }
                let end = EventPlanning.end(start: start, end: article.eventEnd)
                return start < dayEnd && end > dayStart && end > now
            }
            .sorted { ($0.eventStart ?? now, $0.id) < ($1.eventStart ?? now, $1.id) }
            .prefix(3))

        let eligible = articles.filter {
            enabledSourceIDs.contains($0.sourceID) && interests.contains($0.category) && !$0.isCancelled
        }
        let byID = Dictionary(eligible.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        if let aiBrief, aiBrief.day == today {
            let validPoints = aiBrief.points.filter { byID[$0.articleID] != nil }
            aiPoints = validPoints
            aiArticles = byID
        } else {
            aiPoints = []
            aiArticles = [:]
        }

        if aiPoints.isEmpty {
            let savedIDs = Set(savedEvents.map(\.id))
            let recentNews = eligible.filter {
                $0.eventStart == nil && !$0.isSafetyAlert && !$0.dateIsEstimated && $0.published <= now
                    && now.timeIntervalSince($0.published) < 48 * 3600
            }.sorted { ($0.published, $0.id) > ($1.published, $1.id) }
            let todayEvents = eligible.filter { article in
                guard !savedIDs.contains(article.id), !article.isAwayGame,
                    let start = article.eventStart, start > now, start < dayEnd
                else { return false }
                return true
            }.sorted { ($0.eventStart ?? now, $0.id) < ($1.eventStart ?? now, $1.id) }
            var combined = Array(recentNews.prefix(3))
            if combined.count < 3 {
                combined += Array(todayEvents.prefix(3 - combined.count))
            }
            fallbackHeadlines = combined
        } else {
            fallbackHeadlines = []
        }
    }
}
