import Foundation
import Testing

@testable import UMDEvents

struct SummerClassTests {
    /// Cut down from https://app.testudo.umd.edu/soc/202705/sections?courseIds=AAAS100
    private let html = """
        <div class="sections-container"><div class="section delivery-f2f">
        <span class="section-id">
            0201
        </span>
        <span class="section-instructor">Jason Nichols</span>
        <div>Meets <span class="section-start-date">July 12, 2027</span> - <span class="section-end-date">August 20, 2027</span></div>
        <div class="section-day-time-group push_two five columns"><span class="section-days">TuWTh</span>
        <span class="class-start-time">10:00am</span> - <span class="class-end-time">12:15pm</span></div>
        <a><span class="building-code">TYD</span> <span class="class-room">1108</span></a>
        </div><div class="section delivery-online">
        <span class="section-id">WB11</span>
        <div>Meets <span class="section-start-date">June 1, 2027</span> - <span class="section-end-date">July 9, 2027</span></div>
        <div class="section-day-time-group push_two five columns"><span class="elms-class-message">Class time/details on ELMS</span></div>
        <span class="class-room">ONLINE</span></div></div>
        """

    private func campus(_ text: String) throws -> Date { try #require(ICalParser.parseDate(text, params: [:])) }

    private func parsed() throws -> [ClassSection] { try TestudoPage.parse(html, course: "AAAS100", term: "202705") }

    @Test func readsTheOfficialPage() throws {
        let sections = try parsed()
        #expect(sections.map(\.id) == ["202705|AAAS100-0201", "202705|AAAS100-WB11"])
        #expect(sections[0].meetings == [.init(weekdays: [3, 4, 5], start: 600, end: 735, place: "TYD 1108")])
        #expect(sections[0].instructors == ["Jason Nichols"])
        #expect(sections.map(\.first) == ["2027-07-12", "2027-06-01"] && sections.map(\.last) == ["2027-08-20", "2027-07-09"])
        #expect(sections[1].meetings.isEmpty && sections[1].lectureHasNoTime == true)
        #expect(try TestudoPage.parse("<div></div>", course: "AAAS100", term: "202705").isEmpty)
        #expect(throws: (any Error).self) {
            try TestudoPage.parse(html.replacing("July 12, 2027", with: "TBA"), course: "AAAS100", term: "202705")
        }
    }

    @Test func summerClassesOnlyMeetInTheirSession() throws {
        let sections = try parsed()
        let window = try campus("20270601")..<campus("20270901")
        let days = Schedule.classBlocks(sections, in: window).map { AcademicTerm.day($0.start) }
        #expect(days.first == "2027-07-13" && days.last == "2027-08-19" && days.count == 18)
        // Holidays still count, and a class can start before the term does.
        var early = sections[0]
        early.term = "202701"
        early.first = "2027-01-25"
        early.last = "2027-03-20"
        let spring = Schedule.classBlocks([early], in: try campus("20270101")..<campus("20270601")).map { AcademicTerm.day($0.start) }
        #expect(spring.first == "2027-01-26" && spring.last == "2027-03-11")
    }

    @Test func combinesBothListings() throws {
        let official = try parsed()
        var copy = official[0]
        copy.first = nil
        copy.last = nil
        let failed = Result<[ClassSection], Error>.failure(URLError(.badServerResponse))
        #expect(try CourseCatalog.merge(copy: .success([copy]), official: official, isSummer: true) == [official[0]])
        #expect(try CourseCatalog.merge(copy: failed, official: official, isSummer: true) == official)
        #expect(try CourseCatalog.merge(copy: .success([copy]), official: nil, isSummer: false) == [copy])
        // Without dates it would look like it runs all summer.
        #expect(throws: (any Error).self) { try CourseCatalog.merge(copy: .success([copy]), official: nil, isSummer: true) }
        #expect(throws: (any Error).self) { try CourseCatalog.merge(copy: failed, official: nil, isSummer: false) }
    }

    @Test func classesThatEndEarlyHaveNoFinalInTheTimetable() {
        var section = ClassSection(
            course: "CMSC132", number: "0101", term: "202701", instructors: [],
            meetings: [.init(weekdays: [2], start: 660, end: 710, place: "IRB 0324")], first: "2027-02-15", last: "2027-05-11")
        #expect(FinalExam(section) != nil)
        section.last = "2027-03-10"
        #expect(FinalExam(section) == nil)
    }

    @Test func missingDatesAreNotAChange() async throws {
        let saved = try parsed()
        let lookup: ClassCheck.Lookup = { _, _ in
            saved.map { section in
                var section = section
                section.first = nil
                section.last = nil
                return section
            }
        }
        #expect(await ClassCheck.run(saved, lookup: lookup).foundNothing)
        let moved: ClassCheck.Lookup = { _, _ in
            saved.map { section in
                var section = section
                section.last = "2027-08-13"
                return section
            }
        }
        #expect(await ClassCheck.run([saved[0]], lookup: moved).changes.count == 1)
    }

    @Test func readsAverageGrades() {
        #expect(CourseGrades.parse(Data(#"{"average_gpa":2.56,"professors":[]}"#.utf8)) == 2.56)
        #expect(CourseGrades.parse(Data(#"{"average_gpa":null}"#.utf8)) == nil)
        #expect(CourseGrades.parse(Data(#"{"error":"course not found"}"#.utf8)) == nil)
        #expect(CourseGrades.page("CMSC216").absoluteString == "https://planetterp.com/course/CMSC216")
    }
}
