import Foundation
import Testing
import UserNotifications

@testable import UMDEvents

struct FinalExamTests {
    /// Fri 2026-12-25 13:00 in College Park
    private let now = Date(timeIntervalSince1970: 1_798_221_600)

    private func section(_ course: String, _ days: [Int], _ hour: Int, _ minute: Int = 0, term: String = "202701") -> ClassSection {
        let start = hour * 60 + minute
        return ClassSection(course: course, number: "0101", term: term, instructors: [],
                            meetings: [.init(weekdays: days, start: start, end: start + 75, place: "IRB 0324")])
    }

    private func start(_ section: ClassSection) -> String? {
        FinalExam(section)?.start.formatted(
            Date.VerbatimFormatStyle(
                format: "\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)",
                timeZone: ICalParser.defaultTimeZone, calendar: .init(identifier: .gregorian)))
    }

    @Test func followsTheRegistrarsTimetable() throws {
        #expect(start(section("HIST200", [2, 4, 6], 11)) == "17 10:30")
        #expect(start(section("HIST200", [2, 4], 14)) == "18 16:00")
        #expect(start(section("HIST200", [3, 5], 9, 30)) == "14 10:30")
        #expect(start(section("HIST200", [5], 17)) == "19 18:30")
        // Common exams ignore the class time.
        #expect(start(section("CMSC132", [2, 4, 6], 11)) == "14 18:30")
        #expect(start(section("MATH140H", [3, 5], 8)) == "13 16:00")
        #expect(start(section("STAT100", [2], 9)) == "13 16:00")
        #expect(start(section("JAPN102", [2, 3, 4, 5, 6], 9)) == "17 13:30")
        let exam = try #require(FinalExam(section("CMSC132", [2], 11)))
        #expect(exam.end.timeIntervalSince(exam.start) == 7200)
    }

    @Test func eveningClassesKeepTheirTime() {
        #expect(start(section("INST327", [3], 18)) == "18 18:00")
        #expect(start(section("INST327", [2, 4], 19, 30)) == "17 19:30")
        #expect(start(section("INST327", [5], 18)) == nil)  // two Thursdays in the exam period
    }

    @Test func leavesUnclearExamsOpen() throws {
        #expect(start(section("HIST200", [2, 4, 6], 8, 50)) == nil)
        #expect(start(section("HIST200", [2, 3], 10)) == nil)
        #expect(start(section("CMSC132", [2, 4, 6], 11, term: "202612")) == nil)
        #expect(start(section("CMSC132", [2, 4, 6], 11, term: "202708")) == nil)
        let online = """
            [{"course":"HIST200","number":"0101","semester":"202701","meetings":[
            {"days":"","room":"ONLINE","building":"","start_time":"","end_time":""},
            {"days":"F","room":"0106","building":"KEY","start_time":"11:00am","end_time":"11:50am"}]}]
            """
        let parsed = try #require(try CourseCatalog.parse(Data(online.utf8)).first)
        #expect(parsed.meetings.count == 1)
        #expect(FinalExam(parsed) == nil)
    }

    @Test func classesSavedBeforeExamsStillLoad() throws {
        let old = """
            [{"course":"HIST200","number":"0101","term":"202701","instructors":[],
            "meetings":[{"weekdays":[2,4,6],"start":660,"end":710,"place":"KEY 0106"}]}]
            """
        let sections = try JSONDecoder().decode([ClassSection].self, from: Data(old.utf8))
        #expect(FinalExam.all(for: sections).count == 1)
    }

    @Test func timetableIsConsistent() throws {
        for (id, table) in ExamTimetable.all {
            let term = try #require(AcademicTerm.all.first { $0.id == id })
            let courses = table.common.values.flatMap { $0 }
            #expect(Set(courses).count == courses.count)
            #expect(courses.allSatisfy { CourseCatalog.query($0)?.course == $0 })
            for slot in Array(table.common.keys) + (table.monWedFri + table.tueThu).map(\.slot) {
                #expect(slot.day > term.last && slot.end - slot.start == 120)
            }
            for (weekday, day) in table.evening {
                let date = try #require(ExamTimetable.Slot(day: day, start: 0, end: 0).date(at: 720))
                #expect(AcademicTerm.campusCalendar.component(.weekday, from: date) == weekday)
            }
        }
    }

    @Test func findsOverlaps() throws {
        let exams = FinalExam.all(for: [section("CMSC216", [3], 11), section("CMSC132", [2], 11), section("CMSC250", [2], 9)])
        #expect(exams.map(\.course) == ["CMSC132", "CMSC216", "CMSC250"])
        #expect(exams[0].overlaps(exams[1]) && !exams[0].overlaps(exams[0]) && !exams[1].overlaps(exams[2]))
    }

    @Test @MainActor func remindsTwiceBeforeEachExam() throws {
        let exams = FinalExam.all(for: [section("CMSC132", [2], 11)])
        let requests = EventReminders.requests(for: [], lead: 1800, exams: exams, examLead: 86_400, now: now)
        #expect(requests.map(\.identifier) == ["reminder|exam|202701|CMSC132|86400", "reminder|exam|202701|CMSC132|3600"])
        let parts = try #require(requests.first?.trigger as? UNCalendarNotificationTrigger).dateComponents
        #expect(parts.calendar?.date(from: parts) == exams[0].start.addingTimeInterval(-86_400))
        #expect(EventReminders.requests(for: [], lead: 1800, exams: exams, examLead: 0, now: now).isEmpty)
        let dayOf = exams[0].start.addingTimeInterval(-7200)
        #expect(EventReminders.requests(for: [], lead: 0, exams: exams, examLead: 86_400, now: dayOf).count == 1)
    }

    @Test @MainActor func siriAnswersExams() {
        let answer = CampusAnswers.finalExams([section("CMSC250", [2], 9), section("CMSC132", [2], 11)], now: now)
        #expect(answer.rows.map(\.title) == ["CMSC132", "CMSC250"])
        #expect(answer.text.contains("CMSC132"))
        #expect(CampusAnswers.finalExams([section("CMSC132", [2], 11, term: "202708")], now: now).rows.isEmpty)
    }

    @Test @MainActor func correctionsReplaceTheTimetable() throws {
        let classes = [section("CMSC132", [2], 11), section("CMSC250", [2], 9), section("HIST200", [5], 18)]
        let own = try #require(FinalExam(classes[1])).start.addingTimeInterval(86_400)
        let corrections = [
            classes[0].id: ExamCorrection(room: "IRB 0324"),
            classes[1].id: ExamCorrection(start: own, minutes: 90),
            classes[2].id: ExamCorrection(noFinal: true),
        ]
        let exams = FinalExam.all(for: classes, corrections: corrections)
        #expect(exams.map(\.course) == ["CMSC132", "CMSC250"])
        #expect(exams[0].place == "IRB 0324" && !exams[0].hasOwnTime && exams[0].start == FinalExam(classes[0])?.start)
        #expect(exams[1].start == own && exams[1].end == own.addingTimeInterval(5400) && exams[1].hasOwnTime)
        // A time can also be entered where the timetable has none.
        #expect(FinalExam(classes[2], correction: ExamCorrection(start: own))?.start == own)

        let requests = EventReminders.requests(for: [], lead: 0, exams: exams, examLead: 86_400, now: now)
        #expect(requests.count == 4)
        #expect(requests[0].content.body.contains("IRB 0324"))
        let answer = CampusAnswers.finalExams(classes, corrections: corrections, now: now)
        #expect(answer.text.contains("Brendan Iribe Center 0324"))
        #expect(answer.rows.map(\.title) == ["CMSC132", "CMSC250"])
    }

    @Test func roomsMatchTheMap() {
        for text in ["IRB0324", " irb 0324 ", "IRB-0324"] { #expect(ExamCorrection.tidyRoom(text) == "IRB 0324") }
        #expect(ExamCorrection.tidyRoom("Cole Field House") == "Cole Field House")
        #expect(ExamCorrection.tidyRoom(" ") == "")
    }

    @Test @MainActor func correctionsAreKeptPerSection() throws {
        let name = "FinalExamTests.corrections"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        var moved = section("CMSC132", [2], 11)
        settings.addClass(moved)
        settings.examCorrections[moved.id] = ExamCorrection(room: "IRB 0324")
        // A new time for the same section keeps it, another section starts over.
        moved.meetings[0].start += 60
        settings.addClass(moved)
        #expect(AppSettings(defaults: defaults).examCorrections[moved.id]?.room == "IRB 0324")
        moved.number = "0201"
        settings.addClass(moved)
        #expect(AppSettings(defaults: defaults).examCorrections.isEmpty)
    }
}
