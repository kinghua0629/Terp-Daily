import Foundation

/// A class section the user picked. Stored on the device; its weekly meetings count as busy time.
struct ClassSection: Codable, Hashable, Identifiable, Sendable {
    struct Meeting: Codable, Hashable, Sendable {
        /// Calendar weekdays: 1 is Sunday.
        var weekdays: [Int]
        /// Minutes after midnight, campus time.
        var start: Int
        var end: Int
        var place: String
    }

    var course: String
    var number: String
    var term: String
    var instructors: [String]
    /// Empty for online sections without a set time.
    var meetings: [Meeting]
    /// The lecture is online or unscheduled, so `meetings` holds only discussions or labs.
    /// Nil for classes added before this was recorded.
    var lectureHasNoTime: Bool?
    /// First and last day, "yyyy-MM-dd", when they differ from the term's: summer sessions and 12-week classes.
    var first: String?
    var last: String?

    var id: String { "\(term)|\(course)-\(number)" }
}

/// Class dates from https://provost.umd.edu/calendar (checked 2026-12-25). The course API doesn't provide them.
/// Add the next year here; terms that aren't listed can't be picked. Summer covers all its sessions,
/// and each summer section brings its own dates.
struct AcademicTerm: Identifiable, Hashable, Sendable {
    let id: String
    let first: String
    let last: String
    /// First and last day off, inclusive.
    let breaks: [[String]]

    static let all = [
        AcademicTerm(id: "202612", first: "2027-01-04", last: "2027-01-22", breaks: [["2027-01-18", "2027-01-18"]]),
        AcademicTerm(id: "202701", first: "2027-01-27", last: "2027-05-11", breaks: [["2027-03-14", "2027-03-21"]]),
        AcademicTerm(
            id: "202705", first: "2027-06-01", last: "2027-08-20",
            breaks: [["2027-06-18", "2027-06-18"], ["2027-07-05", "2027-07-05"]]),
        AcademicTerm(
            id: "202708", first: "2027-08-30", last: "2027-12-13",
            breaks: [["2027-09-06", "2027-09-06"], ["2027-10-11", "2027-10-12"], ["2027-11-24", "2027-11-28"]]),
        AcademicTerm(id: "202712", first: "2028-01-03", last: "2028-01-21", breaks: [["2028-01-17", "2028-01-17"]]),
        AcademicTerm(id: "202801", first: "2028-01-26", last: "2028-05-09", breaks: [["2028-03-19", "2028-03-26"]]),
        AcademicTerm(
            id: "202805", first: "2028-05-30", last: "2028-08-18",
            breaks: [["2028-06-19", "2028-06-19"], ["2028-07-04", "2028-07-04"]]),
        AcademicTerm(
            id: "202808", first: "2028-08-28", last: "2028-12-11",
            breaks: [["2028-09-04", "2028-09-04"], ["2028-10-09", "2028-10-10"], ["2028-11-22", "2028-11-26"]]),
        AcademicTerm(id: "202812", first: "2029-01-02", last: "2029-01-22", breaks: [["2029-01-15", "2029-01-15"]]),
        AcademicTerm(id: "202901", first: "2029-01-24", last: "2029-05-08", breaks: [["2029-03-11", "2029-03-18"]]),
        AcademicTerm(
            id: "202905", first: "2029-05-29", last: "2029-08-17",
            breaks: [["2029-06-19", "2029-06-19"], ["2029-07-04", "2029-07-04"]]),
    ]

    static func current(now: Date = .now) -> [AcademicTerm] {
        let today = day(now)
        return all.filter { $0.last >= today }
    }

    var title: String {
        let year = String(first.prefix(4))
        return switch id.suffix(2) {
        case "01": String(localized: "Spring \(year)")
        case "05": String(localized: "Summer \(year)")
        case "08": String(localized: "Fall \(year)")
        default: String(localized: "Winter \(year)")
        }
    }

    var isSummer: Bool { id.hasSuffix("05") }

    /// Whether `section` can meet on `day`, which is "yyyy-MM-dd" and so sorts by date.
    func hasClasses(on day: String, for section: ClassSection) -> Bool {
        day >= section.first ?? first && day <= section.last ?? last && !breaks.contains { day >= $0[0] && day <= $0[1] }
    }

    static func day(_ date: Date) -> String {
        let parts = campusCalendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static let campusCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = ICalParser.defaultTimeZone
        return calendar
    }()
}

extension Schedule {
    /// Every class meeting inside `window`, skipping breaks and days outside the term.
    static func classBlocks(_ sections: [ClassSection], in window: Range<Date>) -> [Block] {
        let calendar = AcademicTerm.campusCalendar
        let terms = Dictionary(uniqueKeysWithValues: AcademicTerm.all.map { ($0.id, $0) })
        var blocks: [Block] = []
        var date = calendar.startOfDay(for: window.lowerBound)
        while date < window.upperBound {
            let day = AcademicTerm.day(date)
            let weekday = calendar.component(.weekday, from: date)
            for section in sections where terms[section.term]?.hasClasses(on: day, for: section) == true {
                for meeting in section.meetings where meeting.weekdays.contains(weekday) {
                    guard let start = calendar.date(bySettingHour: meeting.start / 60, minute: meeting.start % 60, second: 0, of: date),
                        let end = calendar.date(bySettingHour: meeting.end / 60, minute: meeting.end % 60, second: 0, of: date)
                    else { continue }
                    blocks.append(Block(start: start, end: end, title: section.course, url: nil, place: meeting.place, kind: .classMeeting))
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
        }
        return blocks
    }
}

/// Looks up sections on umd.io, a public copy of the Schedule of Classes, and in the Schedule of Classes itself,
/// which has the dates of summer sessions and lists new terms earlier. Only the course and term are sent.
enum CourseCatalog {
    struct Query: Equatable {
        var course: String
        var number: String?
    }

    /// Accepts "cmsc132", "CMSC 132" and "CMSC132-0101".
    static func query(_ text: String) -> Query? {
        let text = text.folding(options: .widthInsensitive, locale: nil).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let pattern = HTMLText.regex(#"^([A-Z]{4})\s*([0-9]{3}[A-Z]{0,2})(?:[\s-]+([A-Z0-9]{1,4}))?$"#, [])
        guard let match = HTMLText.matches(pattern, in: text).first,
            let department = HTMLText.group(match, 1, in: text), let code = HTMLText.group(match, 2, in: text)
        else { return nil }
        return Query(course: department + code, number: HTMLText.group(match, 3, in: text))
    }

    static func sections(_ query: Query, term: String) async throws -> [ClassSection] {
        async let official = try? TestudoPage.sections(query.course, term: term)
        let copy: Result<[ClassSection], Error>
        do { copy = .success(try await copiedSections(query.course, term: term)) } catch { copy = .failure(error) }
        let found = try merge(copy: copy, official: await official, isSummer: term.hasSuffix("05"))
        return found.filter { query.number == nil || $0.number.hasPrefix(query.number!) }
            .sorted { $0.number < $1.number }
    }

    /// umd.io's sections with the official dates. Without umd.io, the official page alone will do.
    static func merge(copy: Result<[ClassSection], Error>, official: [ClassSection]?, isSummer: Bool) throws -> [ClassSection] {
        guard case .success(let copied) = copy, !copied.isEmpty else { return try official ?? copy.get() }
        // Without its dates a summer class would seem to run all summer.
        guard official != nil || !isSummer else { throw URLError(.cannotParseResponse) }
        let dated = Dictionary((official ?? []).map { ($0.number, $0) }, uniquingKeysWith: { first, _ in first })
        return copied.map { section in
            var section = section
            section.first = dated[section.number]?.first
            section.last = dated[section.number]?.last
            return section
        }
    }

    private static func copiedSections(_ course: String, term: String) async throws -> [ClassSection] {
        var found: [ClassSection] = []
        for page in 1...5 {
            var url = URLComponents(string: "https://api.umd.io/v1/courses/sections")!
            url.queryItems = [
                URLQueryItem(name: "course_id", value: course), URLQueryItem(name: "semester", value: term),
                URLQueryItem(name: "per_page", value: "100"), URLQueryItem(name: "page", value: String(page)),
            ]
            let batch = try parse(try await FeedFetcher.download(url.url!))
            found += batch
            if batch.count < 100 { break }
        }
        return found
    }

    private struct Wire: Decodable {
        struct Meeting: Decodable {
            var days: String?
            var room: String?
            var building: String?
            var start_time: String?
            var end_time: String?
        }
        var course: String
        var number: String
        var semester: String
        var instructors: [String]?
        var meetings: [Meeting]?
    }

    static func parse(_ data: Data) throws -> [ClassSection] {
        try JSONDecoder().decode([Wire].self, from: data).map { wire in
            let parsed = (wire.meetings ?? []).map {
                meeting(days: $0.days, start: $0.start_time, end: $0.end_time, place: [$0.building, $0.room])
            }
            return ClassSection(
                course: wire.course, number: wire.number, term: wire.semester,
                instructors: wire.instructors ?? [], meetings: parsed.compactMap { $0 },
                lectureHasNoTime: parsed.first.map { $0 == nil })
        }
    }

    /// Nil without a set time, as for online classes.
    static func meeting(days: String?, start: String?, end: String?, place: [String?]) -> ClassSection.Meeting? {
        let days = weekdays(days ?? "")
        guard !days.isEmpty, let start = minutes(start ?? ""), let end = minutes(end ?? ""), end > start else { return nil }
        return .init(weekdays: days, start: start, end: end,
                     place: place.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " "))
    }

    /// "MWF", "TuTh"
    static func weekdays(_ text: String) -> [Int] {
        let codes = [("Su", 1), ("M", 2), ("Tu", 3), ("W", 4), ("Th", 5), ("F", 6), ("Sa", 7)]
        var rest = text[...]
        var days: [Int] = []
        while !rest.isEmpty {
            guard let (code, day) = codes.first(where: { rest.hasPrefix($0.0) }) else { return [] }
            days.append(day)
            rest = rest.dropFirst(code.count)
        }
        return days
    }

    /// "11:50am" → minutes after midnight
    static func minutes(_ text: String) -> Int? {
        let text = text.lowercased()
        guard text.hasSuffix("am") || text.hasSuffix("pm") else { return nil }
        let parts = text.dropLast(2).split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (1...12).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
        return (parts[0] % 12 + (text.hasSuffix("pm") ? 12 : 0)) * 60 + parts[1]
    }
}
