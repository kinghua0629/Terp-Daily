import Foundation

/// Monday through Sunday in College Park. A bookmark stays separate from calendar busy time.
struct AcademicWeek {
    struct Entry: Identifiable {
        enum Kind { case meeting, exam, event, calendar, deadline }
        let kind: Kind
        let title: String
        var start: Date
        var end: Date
        var allDay = false
        var place: String?
        var articleID: String?
        var estimated = false
        var id: String { articleID ?? "\(kind)|\(start)|\(end)|\(title)|\(place ?? "")" }
    }

    struct Day: Identifiable {
        let id: Date
        let entries: [Entry]
    }

    let days: [Day]
    let window: Range<Date>

    static func range(containing date: Date) -> Range<Date> {
        let calendar = AcademicTerm.campusCalendar
        let offset = (calendar.component(.weekday, from: date) + 5) % 7
        let today = calendar.startOfDay(for: date)
        let monday = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
        return monday..<(calendar.date(byAdding: .day, value: 7, to: monday) ?? monday)
    }

    init(
        containing date: Date, classes: [ClassSection], corrections: [String: ExamCorrection], saved: [Article],
        calendarBlocks: [Schedule.Block] = [], deadlines: [RegistrationDeadline] = RegistrationDeadline.all
    ) {
        let calendar = AcademicTerm.campusCalendar
        let week = Self.range(containing: date)
        window = week
        var items = Schedule.classBlocks(classes, in: week).map {
            Entry(kind: .meeting, title: $0.title, start: $0.start, end: $0.end, place: $0.place)
        }
        for exam in FinalExam.all(for: classes, corrections: corrections) where week.contains(exam.start) {
            items.append(
                Entry(
                    kind: .exam, title: exam.title, start: exam.start, end: exam.end, place: exam.place,
                    estimated: !exam.hasOwnTime))
        }
        for deadline in deadlines where week.contains(deadline.date()) {
            items.append(
                Entry(
                    kind: .deadline, title: deadline.kind.title, start: deadline.date(), end: deadline.date(),
                    allDay: true))
        }
        let events = saved.filter { $0.isSaved && !$0.isCancelled && $0.eventStart != nil }
        for event in events {
            guard let start = event.eventStart else { continue }
            let end = EventPlanning.end(start: start, end: event.eventEnd)
            items.append(
                Entry(
                    kind: .event, title: event.listTitle, start: start, end: end, allDay: event.isAllDay,
                    place: event.location, articleID: event.id, estimated: !event.isAllDay && end != event.eventEnd))
        }
        for block in calendarBlocks where block.kind == .calendar {
            if let url = block.url, events.contains(where: { $0.link == url && $0.eventStart == block.start }) {
                continue
            }
            items.append(Entry(kind: .calendar, title: block.title, start: block.start, end: block.end))
        }
        days = (0..<7).compactMap { index in
            guard let start = calendar.date(byAdding: .day, value: index, to: week.lowerBound),
                let end = calendar.date(byAdding: .day, value: 1, to: start)
            else { return nil }
            let entries = items.filter { $0.start < end && $0.end > start }.sorted {
                if $0.allDay != $1.allDay { return $0.allDay }
                return ($0.start, $0.id) < ($1.start, $1.id)
            }
            return Day(id: start, entries: entries)
        }
    }
}

struct TermProgress {
    let start: Date
    let last: Date
    let fraction: Double
    let nextBreak: Date?
    let nextExam: FinalExam?

    init?(term: AcademicTerm, exams: [FinalExam], now: Date) {
        let calendar = AcademicTerm.campusCalendar
        guard let first = CampusDay.date(term.first), let final = CampusDay.date(term.last) else { return nil }
        start = calendar.startOfDay(for: first)
        last = calendar.startOfDay(for: final)
        let total = Self.days(from: start, to: last) + 1
        guard total > 0 else { return nil }
        fraction = min(1, max(0, Double(Self.days(from: start, to: now)) / Double(total)))
        nextBreak = term.breaks.compactMap { period in
            guard let end = period.last, end >= AcademicTerm.day(now) else { return nil }
            return period.first.flatMap(CampusDay.date)
        }.min()
        nextExam = exams.filter { $0.id.hasPrefix(term.id + "|") && $0.end > now }.min { $0.start < $1.start }
    }

    static func days(from start: Date, to end: Date) -> Int {
        let calendar = AcademicTerm.campusCalendar
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end))
            .day ?? 0
    }
}

extension AcademicWeek.Entry {
    /// Wall-clock positions keep a 9 a.m. class on the same line across a daylight saving change.
    func hours(on day: Date, calendar: Calendar) -> ClosedRange<Double> {
        func hour(_ date: Date) -> Double {
            Double(calendar.component(.hour, from: date)) + Double(calendar.component(.minute, from: date)) / 60
        }
        let from = start < day ? 0 : hour(start)
        let until = calendar.isDate(end, inSameDayAs: day) ? hour(end) : 24
        return from...max(from, until)
    }
}
