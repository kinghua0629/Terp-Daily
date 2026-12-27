import Foundation

/// Reads the public Schedule of Classes page of one course.
enum TestudoPage {
    private static let section = HTMLText.regex(#"<div class="section delivery-.*?(?=<div class="section delivery-|$)"#)
    private static let row = HTMLText.regex(#"<div class="section-day-time-group.*?(?=<div class="section-day-time-group|$)"#)

    static func sections(_ course: String, term: String) async throws -> [ClassSection] {
        var url = URLComponents(string: "https://app.testudo.umd.edu/soc/\(term)/sections")!
        url.queryItems = [URLQueryItem(name: "courseIds", value: course)]
        let data = try await FeedFetcher.download(url.url!)
        return try parse(String(decoding: data, as: UTF8.self), course: course, term: term)
    }

    /// Throws when a listed section can't be read, so a redesigned page isn't taken for an empty one.
    static func parse(_ html: String, course: String, term: String) throws -> [ClassSection] {
        try pieces(section, in: html).map { html in
            guard let number = text("section-id", in: html), !number.isEmpty else { throw URLError(.cannotParseResponse) }
            let parsed = pieces(row, in: html).map { row in
                CourseCatalog.meeting(
                    days: text("section-days", in: row), start: text("class-start-time", in: row), end: text("class-end-time", in: row),
                    place: [text("building-code", in: row), text("class-room", in: row)])
            }
            let first = text("section-start-date", in: html), last = text("section-end-date", in: html)
            let dates = [first, last].compactMap { $0.flatMap(CampusDay.long) }
            // Dates that are there but unreadable matter as much as a missing section.
            guard first == nil && last == nil || dates.count == 2 && dates[0] <= dates[1] else { throw URLError(.cannotParseResponse) }
            return ClassSection(
                course: course, number: number, term: term, instructors: texts("section-instructor", in: html),
                meetings: parsed.compactMap { $0 }, lectureHasNoTime: parsed.first.map { $0 == nil },
                first: dates.first, last: dates.last)
        }
    }

    private static func pieces(_ regex: NSRegularExpression, in html: String) -> [String] {
        HTMLText.matches(regex, in: html).compactMap { HTMLText.group($0, 0, in: html) }
    }

    private static func text(_ name: String, in html: String) -> String? { texts(name, in: html).first }

    private static func texts(_ name: String, in html: String) -> [String] {
        let span = HTMLText.regex(#"<span class="\#(name)">(.*?)</span>"#)
        return HTMLText.matches(span, in: html).compactMap { HTMLText.group($0, 1, in: html).map(HTMLText.plain) }
    }
}

/// Days as "yyyy-MM-dd", read from the ways university pages write them.
enum CampusDay {
    private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    private static let weekdays = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]

    /// "July 12, 2027" or "Jul 12, 2027"
    static func long(_ text: String) -> String? {
        guard let match = text.lowercased().wholeMatch(of: #/\s*([a-z]{3})[a-z]*\.?\s+(\d{1,2}),\s*(\d{4})\s*/#),
            let month = months.firstIndex(of: String(match.1)), let day = Int(match.2), let year = Int(match.3)
        else { return nil }
        return make(year, month + 1, day)
    }

    /// Nil for a date that doesn't exist, like February 30.
    static func make(_ year: Int, _ month: Int, _ day: Int, weekday: String? = nil) -> String? {
        let calendar = AcademicTerm.campusCalendar
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
            calendar.component(.day, from: date) == day, calendar.component(.month, from: date) == month
        else { return nil }
        if let weekday, weekdays[calendar.component(.weekday, from: date) - 1] != weekday.lowercased().prefix(3) { return nil }
        return AcademicTerm.day(date)
    }

    static func month(_ name: Substring) -> Int? { months.firstIndex(of: name.lowercased().prefix(3).description).map { $0 + 1 } }

    /// Noon on campus.
    static func date(_ day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return AcademicTerm.campusCalendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }
}
