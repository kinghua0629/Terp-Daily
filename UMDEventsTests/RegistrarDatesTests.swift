import Foundation
import Testing

@testable import UMDEvents

/// The page texts are the Registrar's, as posted on December 27, 2026.
struct RegistrarDatesTests {
    private let monWedFri = """
        Class Start Time is Between:|Exam Day|Exam Time
        8am - 8:45am|Thursday, May 13|1:30 p.m. - 3:30 p.m.
        9am - 9:45am|Tuesday, May 18|1:30 p.m. - 3:30 p.m.
        10am - 10:45am|Thursday, May 20|10:30 a.m. - 12:30 p.m.
        11am - 11:45am|Monday, May 17|10:30 a.m. - 12:30 p.m.
        12pm - 12:45pm|Wednesday, May 19|10:30 a.m. - 12:30 p.m.
        1pm - 1:45pm|Friday, May 14|4 p.m. - 6 p.m.
        2pm - 2:45pm|Tuesday, May 18|4 p.m. - 6 p.m.
        3pm - 3:45pm|Monday, May 17|4 p.m. - 6 p.m.
        4pm - 4:45pm|Thursday, May 20|4 p.m. - 6 p.m.
        5pm - 5:45pm|Tuesday, May 18|6:30 p.m. - 8:30 p.m.
        """
    private let tueThu = """
        Class Start Time is Between:|Exam Day|Exam Time
        8am - 9:15am|Wednesday, May 19|1:30 p.m. - 3:30 p.m.
        9:30am - 10:45am|Friday, May 14|10:30 a.m. - 12:30 p.m.
        11am - 12:15pm|Thursday, May 13|10:30 a.m. - 12:30 p.m.
        12:30pm - 1:45pm|Wednesday, May 19|4 p.m. - 6 p.m.
        2pm - 3:15pm|Tuesday, May 18|10:30 a.m. - 12:30 p.m.
        3:30pm - 4:45pm|Thursday, May 20|1:30 p.m. - 3:30 p.m.
        5pm - 5:45pm|Wednesday, May 19|6:30 p.m. - 8:30 p.m.
        """
    private let common = """
        Course|Exam Day|Exam Time
        BMGT230|Thursday, May 13|7:00 p.m. - 9:00 p.m.
        CMSC132|Friday, May 14|6:30 p.m. - 8:30 p.m.
        LANGUAGES see note 1 for courses|Monday, May 17|1:30 p.m. - 3:30 p.m.
        MATH see note 2 for courses|Thursday, May 13|4 p.m. - 6 p.m.
        STAT/DATA100|Thursday, May 13|4 p.m. - 6 p.m.
        """
    private let notes = """
        <p id="languages"><sup>1 </sup>FREN103, FREN203, RUSS202</p>\
        <p id="math"><sup>2</sup> MATH003, 107, 140, 140H, 141</p>
        """

    private func table(_ text: String) -> String {
        "<table class=\"table\"><tbody>" + text.split(separator: "\n").map { line in
            "<tr style=\"x\">" + line.split(separator: "|").map { "<td width=\"1\">\($0)</td>" }.joined() + "</tr>"
        }.joined() + "</tbody></table>"
    }

    private func page(first: String? = nil, common: String? = nil, notes: String? = nil) -> String {
        """
        <h1>Spring 2027 Final Exams</h1><table><tr><td>Offices close at 3 p.m. on December 23, 2026.</td></tr></table>
        <h5>Courses meeting on MWF, MW, M, W, or F:</h5>\(table(first ?? monWedFri))
        <h5>Courses meeting on TuTh, Tu, or Th:</h5>\(table(tueThu))
        <h3>Common Final Exams</h3>\(table(common ?? self.common))\(notes ?? self.notes)
        """
    }

    private var spring: AcademicTerm { AcademicTerm.all.first { $0.id == "202701" }! }

    @Test func readsTheExamPage() throws {
        let table = try #require(RegistrarDates.exams(page(), term: spring))
        let known = try #require(ExamTimetable.bundled["202701"])
        #expect(table.monWedFri == known.monWedFri && table.tueThu == known.tueThu)
        // May 13 and 20 are both Thursdays, so that evening stays open.
        #expect(table.evening == known.evening)
        for (slot, courses) in table.common { #expect(Set(courses).isSubset(of: known.common[slot] ?? [])) }
        #expect(table.common.values.flatMap { $0 }.count == 12)
        #expect(table.common[.init(day: "2027-05-13", start: 960, end: 1080)]?.contains("MATH140H") == true)
        #expect(try JSONDecoder().decode(ExamTimetable.self, from: JSONEncoder().encode(table)) == table)
    }

    @Test func rejectsPagesItDoesNotFullyUnderstand() throws {
        let fall = try #require(AcademicTerm.all.first { $0.id == "202708" })
        #expect(RegistrarDates.exams(page(), term: fall) == nil)
        // The wrong weekday, a day outside the exam period, an unknown label and a missing note.
        #expect(RegistrarDates.exams(page(first: monWedFri.replacing("Thursday, May 13", with: "Friday, May 13")), term: spring) == nil)
        #expect(RegistrarDates.exams(page(first: monWedFri.replacing("Thursday, May 13", with: "Thursday, June 3")), term: spring) == nil)
        #expect(RegistrarDates.exams(page(common: common + "\nPHYS (all sections)|Friday, May 14|4 p.m. - 6 p.m."), term: spring) == nil)
        #expect(RegistrarDates.exams(page(notes: ""), term: spring) == nil)
        #expect(RegistrarDates.exams(page(notes: notes.replacing("140H", with: "140H and up")), term: spring) == nil)
        // The same course twice.
        #expect(RegistrarDates.exams(page(common: common + "\nCMSC132|Monday, May 17|4 p.m. - 6 p.m."), term: spring) == nil)
        #expect(RegistrarDates.exams("<h1>Spring 2027 Final Exams</h1>", term: spring) == nil)
    }

    // MARK: Deadlines

    private let events = [
        ("Schedule of Classes available", "Sep 18, 2026 (Fri)"),
        ("Last day to cancel registration", "Jan 26, 2027 (Tue)"),
        ("Schedule adjustment period", "Jan 27, 2027 (Wed) - <br>Feb 9, 2027 (Tue)"),
        ("Mandatory waitlist check-in period", "Jan 27, 2027 (Wed) - Feb 10, 2027 (Wed)"),
        ("Last day to drop a course with 100% refund", "Feb 2, 2027 (Tue)"),
        ("Last day to apply for May 2027 graduation", "Feb 9, 2027 (Tue)"),
        ("Last day to drop a course with 80% refund", "Feb 9, 2027 (Tue)"),
        ("Last day to <a href=\"/w\"> withdraw from all courses</a> with 80% refund", "Feb 9, 2027 (Tue)"),
        ("Last day to <a href=\"/w\"> withdraw from all courses</a> with 60% refund", "Feb 16, 2027 (Tue)"),
        ("Last day to <a href=\"/w\"> withdraw from all courses</a> with 40% refund", "Feb 23, 2027 (Tue)"),
        ("Last day to <a href=\"/w\"> withdraw from all courses</a> with 20% refund", "Mar 2, 2027 (Tue)"),
        ("Last Day to drop a course with a W", "Apr 13, 2027 (Tue)"),
        ("Last day to <a href=\"/w\"> withdraw from all courses</a> with 0% refund", "May 11, 2027 (Tue)"),
    ]

    private func deadlines(_ events: [(String, String)]) -> String {
        """
        <select><option value="447"  selected="selected">Spring 2027</option><option value="435" >Fall 2026</option></select>
        <table><tr><th>Event</th><th>Date</th></tr>
        """ + events.map { "<tr>\n<td class=\"x\"><strong>\($0.0)</strong><br>More text.</td>\n<td><span>\($0.1)</span> </td></tr>" }.joined()
            + "</table>"
    }

    @Test func readsTheDeadlinesPage() throws {
        let html = deadlines(events)
        #expect(RegistrarDates.deadlineTerms(html) == ["202701": "447", "202608": "435"])
        let list = try #require(RegistrarDates.deadlines(html, term: spring))
        #expect(Set(list) == Set(RegistrationDeadline.all.filter { $0.term == "202701" }))
        #expect(try JSONDecoder().decode([RegistrationDeadline].self, from: JSONEncoder().encode(list)) == list)
    }

    @Test func rejectsIncompleteDeadlines() throws {
        #expect(RegistrarDates.deadlines(deadlines(events.dropLast()), term: spring) == nil)
        var wrong = events
        wrong[1].1 = "Jan 26, 2027 (Mon)"
        #expect(RegistrarDates.deadlines(deadlines(wrong), term: spring) == nil)
        wrong[1].1 = "Jan 26, 2028 (Wed)"
        #expect(RegistrarDates.deadlines(deadlines(wrong), term: spring) == nil)
        let fall = try #require(AcademicTerm.all.first { $0.id == "202708" })
        #expect(RegistrarDates.deadlines(deadlines(events), term: fall) == nil)
    }

    @Test func readsDays() {
        #expect(CampusDay.long("July 12, 2027") == "2027-07-12")
        #expect(CampusDay.long("Feb 30, 2027") == nil)
        #expect(CampusDay.make(2027, 5, 13, weekday: "Thursday") == "2027-05-13")
        #expect(CampusDay.make(2027, 5, 13, weekday: "Fri") == nil)
    }
}
