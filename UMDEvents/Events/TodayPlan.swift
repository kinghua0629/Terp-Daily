import Foundation

/// What's next, and which campus events fit before it. The Today section and Siri share this.
/// All days are campus days, and gaps are measured in absolute time.
@MainActor
struct TodayPlan {
    /// Time left free on both sides of a suggested event. It isn't an estimate of the walk.
    static let buffer: TimeInterval = 600
    static let limit = 3

    struct Item: Equatable {
        enum Kind { case classMeeting, exam, calendar, saved }

        let kind: Kind
        let title: String
        let start: Date
        let end: Date
        var place: String?
        /// Bookmarked events only.
        var articleID: String?
    }

    /// In progress right now.
    let current: Item?
    /// Today or tomorrow, whichever comes first: a class, exam, calendar entry or bookmarked event.
    let next: Item?
    /// What the suggestions have to end before. Bookmarks aren't firm plans, so they never count here.
    let deadline: Item?
    let suggestions: [Article]
    /// False without classes or calendar access: the suggestions are then simply the next events.
    let isChecked: Bool

    /// Shown in the section, so the list below can leave it out.
    func lists(_ article: Article) -> Bool {
        current?.articleID == article.id || next?.articleID == article.id || suggestions.contains { $0.id == article.id }
    }

    var isEmpty: Bool { current == nil && next == nil && suggestions.isEmpty }

    init(articles: [Article], schedule: Schedule?, now: Date = .now) {
        let campus = AcademicTerm.campusCalendar
        let today = campus.startOfDay(for: now)
        let tomorrow = campus.date(byAdding: .day, value: 1, to: today) ?? today.addingTimeInterval(86_400)
        let dayAfter = campus.date(byAdding: .day, value: 2, to: today) ?? tomorrow.addingTimeInterval(86_400)

        let blocks = (schedule?.blocks ?? []).filter { $0.end > now }
        let events = articles.filter { !$0.isCancelled && !$0.isAllDay && $0.eventStart != nil }
        let saved = events.filter(\.isSaved).compactMap { article -> Item? in
            guard let start = article.eventStart else { return nil }
            let end = EventPlanning.end(start: start, end: article.eventEnd)
            // Events that run for days aren't something to be at.
            guard end > now, end.timeIntervalSince(start) < 86_400 else { return nil }
            return Item(kind: .saved, title: article.listTitle, start: start, end: end,
                        place: article.location, articleID: article.id)
        }
        // A bookmarked event that is also in the calendar is listed once, as the event.
        let savedLinks = Set(events.filter(\.isSaved).compactMap { event in event.link.map { Listing(url: $0, start: event.eventStart) } })
        let planned = blocks.filter { block in block.url.map { !savedLinks.contains(Listing(url: $0, start: block.start)) } ?? true }
            .map(Item.init)
        let items = (planned + saved).sorted { ($0.start, $0.end, $0.title) < ($1.start, $1.end, $1.title) }
        current = items.last { $0.start <= now }
        next = items.first { $0.start > now && $0.start < dayAfter }
        let deadline = blocks.filter { $0.start > now && $0.start < tomorrow }.min { $0.start < $1.start }.map(Item.init)
        self.deadline = deadline
        isChecked = schedule != nil

        let week = now.addingTimeInterval(7 * 86_400)
        let fitting = events.filter { event in
            guard !event.isSaved, !event.isAwayGame, let start = event.eventStart, start >= now else { return false }
            guard let schedule else { return start < week }
            // Without a real end time there's no telling whether it fits.
            guard start < tomorrow, let end = event.eventEnd, end > start,
                  schedule.window.contains(start), schedule.window.contains(end) else { return false }
            let from = start.addingTimeInterval(-Self.buffer), until = end.addingTimeInterval(Self.buffer)
            if let deadline, until > deadline.start { return false }
            return !blocks.contains { $0.start < until && $0.end > from }
        }
        suggestions = Array(fitting.sorted { ($0.eventStart ?? now, $0.id) < ($1.eventStart ?? now, $1.id) }.prefix(Self.limit))
    }

    private struct Listing: Hashable {
        let url: URL
        let start: Date?
    }
}

extension TodayPlan.Item {
    init(_ block: Schedule.Block) {
        let kind: Kind = switch block.kind {
        case .classMeeting: .classMeeting
        case .exam: .exam
        case .calendar: .calendar
        }
        self.init(kind: kind, title: block.title, start: block.start, end: block.end, place: block.place)
    }
}
