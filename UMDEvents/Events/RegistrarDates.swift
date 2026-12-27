import Foundation
import Synchronization

/// Final exam times and registration deadlines read from the Registrar's website, so later terms and corrections
/// arrive without an app update. The tables that ship with the app fill in until then.
struct RegistrarDates: Codable, Equatable, Sendable {
    /// When every page was last read successfully.
    var checked: Date?
    /// By term, like "202701".
    var exams: [String: ExamTimetable] = [:]
    var deadlines: [String: [RegistrationDeadline]] = [:]
    /// The deadlines page of each term.
    var pages: [String: URL] = [:]

    private static let key = "registrarDates"
    private static let stored = Mutex(
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(RegistrarDates.self, from: $0) } ?? RegistrarDates())

    static var current: RegistrarDates { stored.withLock { $0 } }

    /// Reads the pages at most once a day. A page that can't be read changes nothing and is tried again next time.
    static func update(now: Date = .now) async {
        #if DEBUG
        // Tests check against the tables in the app.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        #endif
        let old = current
        if let checked = old.checked, (0..<86_400).contains(now.timeIntervalSince(checked)) { return }
        let terms = AcademicTerm.current(now: now)
        async let spring = page(examsPage + "spring")
        async let fall = page(examsPage + "fall")
        async let first = page(deadlinesPage)

        var new = old
        var complete = true
        for html in [await spring, await fall] {
            guard let html, let term = examTerm(html) else {
                complete = false
                continue
            }
            // The page of a term that's over stays up until the next one is posted.
            guard let term = terms.first(where: { $0.id == term }) else { continue }
            if let table = exams(html, term: term) { new.exams[term.id] = table } else { complete = false }
        }
        let options = await first.map(deadlineTerms) ?? [:]
        if options.isEmpty { complete = false }
        for term in terms {
            guard let option = options[term.id] else { continue }
            let address = deadlinesPage + "?field_academic_terms_target_id=" + option
            guard let html = await page(address), let list = deadlines(html, term: term) else {
                complete = false
                continue
            }
            new.deadlines[term.id] = list
            new.pages[term.id] = URL(string: address)
        }
        let ids = Set(terms.map(\.id))
        new.exams = new.exams.filter { ids.contains($0.key) }
        new.deadlines = new.deadlines.filter { ids.contains($0.key) }
        new.pages = new.pages.filter { ids.contains($0.key) }
        if complete { new.checked = now }
        guard new != old else { return }
        let result = new
        stored.withLock { $0 = result }
        UserDefaults.standard.set(try? JSONEncoder().encode(result), forKey: key)
    }

    private static let examsPage = "https://registrar.umd.edu/registration/register-classes/final-exams/"
    private static let deadlinesPage = "https://registrar.umd.edu/calendars/standard-registration-dates-deadlines"

    /// The short timeout keeps a slow answer from using up a background refresh.
    private static func page(_ address: String) async -> String? {
        guard let url = URL(string: address), let data = try? await FeedFetcher.download(url, timeout: 8) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: - Final exams

    private static let table = HTMLText.regex(#"<table\b.*?</table>"#)
    private static let row = HTMLText.regex(#"<tr\b.*?</tr>"#)
    private static let cell = HTMLText.regex(#"<t[dh]\b.*?</t[dh]>"#)

    /// The term a final exams page is for.
    static func examTerm(_ html: String) -> String? {
        termID(in: html, HTMLText.regex(#"(Spring|Fall)\s+(\d{4})\s+Final Exams"#))
    }

    /// Nil unless every row makes sense. A half-understood page could put an exam at the wrong time.
    static func exams(_ html: String, term: AcademicTerm) -> ExamTimetable? {
        guard examTerm(html) == term.id else { return nil }
        var monWedFri: [ExamTimetable.Standard] = []
        var tueThu: [ExamTimetable.Standard] = []
        var common: [ExamTimetable.Slot: [String]] = [:]
        var end = html.startIndex
        for match in HTMLText.matches(table, in: html) {
            guard let range = Range(match.range, in: html) else { return nil }
            let before = HTMLText.plain(String(html[end..<range.lowerBound]))
            end = range.upperBound
            let rows = rows(String(html[range]))
            guard let header = rows.first, header.count == 3, header[1] == "Exam Day", header[2] == "Exam Time" else { continue }
            for row in rows.dropFirst() {
                guard row.count == 3, let slot = slot(day: row[1], time: row[2], term: term) else { return nil }
                if header[0] == "Course" {
                    guard let courses = courses(row[0], html: html) else { return nil }
                    common[slot, default: []] += courses
                } else {
                    guard header[0].hasPrefix("Class Start Time"), let starts = times(row[0]) else { return nil }
                    // The heading above each table says which days it covers.
                    switch (before.contains("MWF"), before.contains("TuTh")) {
                    case (true, false): monWedFri.append(.init(starts: starts, slot: slot))
                    case (false, true): tueThu.append(.init(starts: starts, slot: slot))
                    default: return nil
                    }
                }
            }
        }
        let courses = common.values.flatMap { $0 }
        guard monWedFri.count >= 8, tueThu.count >= 5, courses.count >= 10, Set(courses).count == courses.count,
            !overlap(monWedFri), !overlap(tueThu) else { return nil }
        let days = Set((monWedFri + tueThu).map(\.slot.day) + common.keys.map(\.day))
        return ExamTimetable(monWedFri: monWedFri, tueThu: tueThu, common: common, evening: evenings(days))
    }

    private static func overlap(_ rows: [ExamTimetable.Standard]) -> Bool {
        let sorted = rows.map(\.starts).sorted { $0.lowerBound < $1.lowerBound }
        return zip(sorted, sorted.dropFirst()).contains { $0.overlaps($1) }
    }

    /// Evening classes have their exam on the exam day that matches their weekday. A weekday that comes twice is left open.
    private static func evenings(_ days: Set<String>) -> [Int: String] {
        let calendar = AcademicTerm.campusCalendar
        guard var date = days.min().flatMap(CampusDay.date), let last = days.max().flatMap(CampusDay.date) else { return [:] }
        var found: [Int: [String]] = [:]
        while date <= last {
            if !calendar.isDateInWeekend(date) {
                found[calendar.component(.weekday, from: date), default: []].append(AcademicTerm.day(date))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
        }
        return found.compactMapValues { $0.count == 1 ? $0[0] : nil }
    }

    /// "Thursday, May 13" and "1:30 p.m. - 3:30 p.m."
    private static func slot(day: String, time: String, term: AcademicTerm) -> ExamTimetable.Slot? {
        guard let match = day.wholeMatch(of: #/([A-Z][a-z]+day),\s*([A-Z][a-z]+)\.?\s+(\d{1,2})/#),
            let month = CampusDay.month(match.2), let number = Int(match.3), let year = Int(term.last.prefix(4)),
            let day = CampusDay.make(year, month, number, weekday: String(match.1)),
            let time = times(time), (60...180).contains(time.upperBound - time.lowerBound),
            let last = CampusDay.date(term.last), let date = CampusDay.date(day), date > last,
            date.timeIntervalSince(last) < 15 * 86_400
        else { return nil }
        return .init(day: day, start: time.lowerBound, end: time.upperBound)
    }

    /// "8am - 8:45am" or "1:30 p.m. - 3:30 p.m."
    private static func times(_ text: String) -> ClosedRange<Int>? {
        let text = text.lowercased().filter { !$0.isWhitespace && $0 != "." }.replacing("–", with: "-")
        let parts = text.split(separator: "-").compactMap { part in
            CourseCatalog.minutes(part.contains(":") ? String(part) : part.dropLast(2) + ":00" + part.suffix(2))
        }
        return parts.count == 2 && parts[0] < parts[1] ? parts[0]...parts[1] : nil
    }

    /// "CMSC131", "STAT/DATA100" or "MATH see note 2 for courses"
    private static func courses(_ text: String, html: String) -> [String]? {
        if let match = text.firstMatch(of: #/see note (\d)/#) { return note(String(match.1), html: html) }
        guard let match = text.wholeMatch(of: #/([A-Z]{4}(?:\s*/\s*[A-Z]{4})*)\s*(\d{3}[A-Z]{0,2})/#) else { return nil }
        return match.1.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) + match.2 }
    }

    /// The courses in a footnote, like "MATH003, 107, 113".
    private static func note(_ number: String, html: String) -> [String]? {
        let pattern = HTMLText.regex(#"<p\b[^>]*>\s*<sup>\s*\#(number)\s*</sup>(.*?)</p>"#)
        guard let match = HTMLText.matches(pattern, in: html).first, let list = HTMLText.group(match, 1, in: html) else { return nil }
        var department = ""
        var courses: [String] = []
        for item in HTMLText.plain(list).split(separator: ",") {
            guard let match = item.trimmingCharacters(in: .whitespacesAndNewlines).wholeMatch(of: #/([A-Z]{4})?\s*(\d{3}[A-Z]{0,2})/#)
            else { return nil }
            if let name = match.1 { department = String(name) }
            guard !department.isEmpty else { return nil }
            courses.append(department + match.2)
        }
        return courses.isEmpty ? nil : courses
    }

    // MARK: - Registration deadlines

    /// The page's number for each term it offers.
    static func deadlineTerms(_ html: String) -> [String: String] {
        let option = HTMLText.regex(#"<option value="(\d+)"[^>]*>\s*((?:Spring|Fall)\s+\d{4})\s*</option>"#)
        return HTMLText.matches(option, in: html).reduce(into: [:]) { result, match in
            guard let number = HTMLText.group(match, 1, in: html), let name = HTMLText.group(match, 2, in: html),
                let term = termID(in: name, HTMLText.regex(#"(Spring|Fall)\s+(\d{4})"#)) else { return }
            result[term] = number
        }
    }

    /// Nil unless every deadline the app lists is there with a date that fits the term.
    static func deadlines(_ html: String, term: AcademicTerm) -> [RegistrationDeadline]? {
        let selected = HTMLText.regex(#"<option value="\d+"[^>]*\bselected\b[^>]*>\s*(Spring|Fall)\s+(\d{4})\s*</option>"#)
        guard termID(in: html, selected) == term.id else { return nil }
        let title = HTMLText.regex(#"<strong>(.*?)</strong>"#)
        var found: [String: RegistrationDeadline] = [:]
        for match in HTMLText.matches(row, in: html) {
            guard let html = HTMLText.group(match, 0, in: html), let name = HTMLText.matches(title, in: html).first,
                let name = HTMLText.group(name, 1, in: html).map(HTMLText.plain), let kind = kind(name) else { continue }
            // For a period, the last date counts.
            guard let text = cells(html).last,
                let date = text.matches(of: #/([A-Z][a-z]{2}) (\d{1,2}), (\d{4}) \(([A-Z][a-z]{2})\)/#).last,
                let month = CampusDay.month(date.1), let number = Int(date.2), let year = Int(date.3),
                let day = CampusDay.make(year, month, number, weekday: String(date.4)),
                let first = CampusDay.date(term.first), let time = CampusDay.date(day),
                time > first.addingTimeInterval(-7 * 86_400), day <= term.last, found[kind.key] == nil
            else { return nil }
            found[kind.key] = RegistrationDeadline(term: term.id, day: day, kind: kind)
        }
        guard found.count == RegistrationDeadline.Kind.all.count else { return nil }
        return RegistrationDeadline.Kind.all.compactMap { found[$0.key] }.sorted { $0.day < $1.day }
    }

    private static func kind(_ title: String) -> RegistrationDeadline.Kind? {
        let title = title.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if let match = title.wholeMatch(of: #/last day to withdraw from all courses with (?:a )?(\d+)% refund/#) {
            return Int(match.1).map { .withdraw($0) }
        }
        switch title {
        case "last day to cancel registration": return .cancel
        case "last day to drop a course with 100% refund", "last day to drop a course with a 100% refund": return .dropFullRefund
        case "schedule adjustment period": return .addDrop
        case "mandatory waitlist check-in period": return .waitlist
        case "last day to drop a course with a w": return .dropWithW
        default: return title.hasPrefix("last day to apply for") && title.hasSuffix("graduation") ? .graduation : nil
        }
    }

    // MARK: - Pieces

    private static func rows(_ html: String) -> [[String]] {
        HTMLText.matches(row, in: html).compactMap { HTMLText.group($0, 0, in: html).map(cells) }
    }

    private static func cells(_ html: String) -> [String] {
        HTMLText.matches(cell, in: html).compactMap { HTMLText.group($0, 0, in: html) }
            .map { HTMLText.plain($0).split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: [":"]) }
    }

    private static func termID(in text: String, _ regex: NSRegularExpression) -> String? {
        guard let match = HTMLText.matches(regex, in: text).first, let season = HTMLText.group(match, 1, in: text),
            let year = HTMLText.group(match, 2, in: text) else { return nil }
        return year + (season.lowercased() == "spring" ? "01" : "08")
    }
}
