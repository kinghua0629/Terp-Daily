import Foundation
import Testing

@testable import UMDEvents

@MainActor
struct AcademicPlanningTests {
    private func date(_ day: String) throws -> Date {
        try #require(CampusDay.date(day))
    }

    private func section(_ course: String, _ start: Int, number: String = "0101") -> ClassSection {
        ClassSection(
            course: course, number: number, term: "202701", instructors: [],
            meetings: [.init(weekdays: [2, 4, 6], start: start, end: start + 50, place: "IRB 0324")])
    }

    private func event(_ start: Date) throws -> Article {
        let source = try #require(DefaultSources.all.first { $0.category == .events })
        let item = FetchedItem(
            sourceID: source.id, guid: "game", title: "Game", link: URL(string: "https://example.org/game"),
            summary: "", eventStart: start, eventEnd: start.addingTimeInterval(3600))
        let article = Article(item: item, source: source, now: start)
        article.isSaved = true
        return article
    }

    @Test func weekMergesPlansAndCalendarCopies() throws {
        let now = try date("2027-02-02")
        let course = section("CMSC132", 600)
        let article = try event(now)
        let copy = Schedule.Block(start: now, end: now.addingTimeInterval(3600), title: "Copy", url: article.link)
        let busy = Schedule.Block(start: now, end: now.addingTimeInterval(1800), title: "Study", url: nil)
        let week = AcademicWeek(
            containing: now, classes: [course], corrections: [course.id: .init(start: now, room: "ESJ")],
            saved: [article], calendarBlocks: [copy, busy])
        #expect(week.days.count == 7)
        #expect(AcademicTerm.day(week.window.lowerBound) == "2027-02-01")
        #expect(week.days.flatMap(\.entries).filter { $0.kind == .meeting }.count == 3)
        let tuesday = week.days[1].entries
        #expect(tuesday.count == 4)
        #expect(tuesday.first?.kind == .deadline)
        #expect(tuesday.contains { $0.kind == .event && $0.articleID == article.id })
        #expect(tuesday.contains { $0.kind == .exam && $0.place == "ESJ" && !$0.estimated })
        #expect(tuesday.contains { $0.title == "Study" })
    }

    @Test func springForwardAndBreak() throws {
        let sunday = try date("2027-03-14")
        let range = AcademicWeek.range(containing: sunday)
        #expect(range.upperBound.timeIntervalSince(range.lowerBound) == 167 * 3600)
        let week = AcademicWeek(
            containing: range.upperBound, classes: [section("CMSC132", 600)], corrections: [:], saved: [])
        #expect(week.days.flatMap(\.entries).allSatisfy { $0.kind != .meeting })
        #expect(TermProgress.days(from: sunday, to: range.upperBound) == 1)
    }

    @Test func overnightAndCancelledEvents() throws {
        let start = try date("2027-02-02").addingTimeInterval(11.5 * 3600)
        let article = try event(start)
        func counts() -> [Int] {
            AcademicWeek(containing: start, classes: [], corrections: [:], saved: [article], deadlines: []).days.map {
                $0.entries.count
            }
        }
        #expect(counts() == [0, 1, 1, 0, 0, 0, 0])
        article.eventEnd = start.addingTimeInterval(1800)
        #expect(counts() == [0, 1, 0, 0, 0, 0, 0])
        article.isCancelled = true
        #expect(counts().reduce(0, +) == 0)
    }

    @Test func termProgressAndFinals() throws {
        let term = try #require(AcademicTerm.all.first { $0.id == "202701" })
        let course = section("CMSC132", 600)
        let exams = FinalExam.all(for: [course], corrections: [course.id: .init(start: try date("2027-05-13"))])
        func progress(_ day: String) throws -> TermProgress {
            try #require(TermProgress(term: term, exams: exams, now: date(day)))
        }
        #expect(try progress("2027-01-01").fraction == 0)
        let mid = try progress("2027-03-16")
        #expect((0.4...0.6).contains(mid.fraction))
        #expect(try mid.nextBreak == date("2027-03-14"))
        let readingDay = try progress("2027-05-12")
        #expect(readingDay.fraction == 1)
        #expect(readingDay.nextBreak == nil)
        #expect(readingDay.nextExam?.course == course.course)
        #expect(try progress("2027-05-15").nextExam == nil)
    }

    @Test func previewChecksOverlapAndBothSidesOfShortBreaks() {
        let candidate = section("CMSC132", 600)
        let all = [section("MATH141", 550), section("ENGL101", 660), section("PHYS121", 630), section("CHEM131", 665)]
        let preview = SectionPreview(candidate, classes: all, corrections: [:])
        let classes = preview.findings.filter { $0.candidate.kind == .classMeeting }
        #expect(classes.map(\.gap).sorted() == [-1200, 0, 600])
        #expect(classes.first?.candidate.start != nil)
    }

    @Test func disjointSummerSessionsAndUnscheduledSections() {
        var early = section("CMSC132", 600)
        early.term = "202705"
        early.first = "2027-06-01"
        early.last = "2027-07-09"
        var late = early
        late.course = "CMSC216"
        late.first = "2027-07-12"
        late.last = "2027-08-20"
        #expect(SectionPreview(late, classes: [early], corrections: [:]).findings.isEmpty)
        late.meetings = []
        #expect(SectionPreview(late, classes: [early], corrections: [:]).unknown == ["CMSC216"])
    }

    @Test func replacingCanKeepCorrectionsAndPreviewDoesNotMutate() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        let old = section("CMSC132", 600)
        let new = section(old.course, 600, number: "0201")
        let other = section("MATH141", 780)
        settings.classes = [old, other]
        let correction = ExamCorrection(start: try date("2027-05-13"), room: "IRB 0324")
        settings.examCorrections = [old.id: correction, other.id: correction]
        let preview = SectionPreview(
            new, classes: settings.classes, corrections: settings.examCorrections, keepingExam: true)
        #expect(preview.previous == old)
        #expect(preview.findings.count == 1)
        #expect(preview.findings.first?.candidate.kind == .exam)
        #expect(settings.classes == [old, other])
        #expect(settings.examCorrections[old.id] == correction)
        settings.addClass(new, keepingExam: true)
        let stored = AppSettings(defaults: defaults)
        #expect(stored.examCorrections == [new.id: correction, other.id: correction])
        #expect(!stored.classes.contains(old))
    }

    @Test func registrarExampleAndCumulative() {
        var plan = GPAPlan(courses: [
            .init(credits: "3", grade: .a), .init(credits: "3", grade: .bMinus),
            .init(credits: "4", grade: .cPlus), .init(credits: "3", grade: .f), .init(credits: "4"),
        ])
        #expect(plan.result.semester == 2.253)
        #expect(plan.result.credits == 13)
        #expect(plan.result.cumulative == nil)
        plan.previousGPA = "3,5"
        plan.previousCredits = "12"
        #expect(plan.result.cumulative == 2.852)
        plan.previousGPA = "4.01"
        #expect(plan.result.invalidPrior)
        #expect(plan.result.cumulative == nil)
    }

    @Test func gradeScalesAndInputValidation() throws {
        var plan = GPAPlan()
        let course = section("CMSC132", 600)
        plan.add([course, course])
        #expect(plan.courses.count == 1)
        #expect(plan.result.semester == nil)
        plan.courses[0].grade = .dPlus
        for input in ["-3", "2x", "1.2.3", "0", ""] {
            plan.courses[0].credits = input
            #expect(plan.result.invalidCredits)
            #expect(plan.result.semester == nil)
        }
        plan.courses[0].credits = "1.5"
        #expect(plan.result.semester == 1.3)
        plan.graduate = true
        #expect(plan.result.semester == 0)
        #expect(try JSONDecoder().decode(GPAPlan.self, from: JSONEncoder().encode(plan)) == plan)
    }

    @Test func localGPADraftSurvivesRelaunchAndAcceptsFullWidthNumbers() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        settings.gpaPlan.add([section("CMSC132", 600)])
        settings.gpaPlan.courses[0].credits = "３"
        settings.gpaPlan.courses[0].grade = .aMinus
        let restored = AppSettings(defaults: defaults)
        #expect(restored.gpaPlan.courses.count == 1)
        #expect(restored.gpaPlan.result.semester == 3.7)
        #expect(CourseCatalog.query("ＣＭＳＣ１３２")?.course == "CMSC132")
    }

    @Test func timelineClipsOvernightItemsAtCampusMidnight() throws {
        let calendar = AcademicTerm.campusCalendar
        let day = calendar.startOfDay(for: try date("2027-01-31"))
        let start = day.addingTimeInterval(23.5 * 3600)
        let entry = AcademicWeek.Entry(kind: .event, title: "Late", start: start, end: start.addingTimeInterval(3600))
        #expect(entry.hours(on: day, calendar: calendar) == 23.5...24)
        #expect(entry.hours(on: day.addingTimeInterval(86400), calendar: calendar) == 0...0.5)
    }

    @Test func allEventTimesUseMarylandTime() throws {
        let date = try date("2027-02-02").addingTimeInterval(11 * 3600)
        let article = try event(date)
        let widget = CampusSnapshot.Event(
            story: .init(id: article.id, title: article.title), start: date, location: nil, freeFood: false)
        #expect(article.eventTimeFormat.timeZone == ICalParser.defaultTimeZone)
        #expect(widget.timeFormat(at: date).timeZone == ICalParser.defaultTimeZone)
        article.isAllDay = true
        #expect(article.eventTimeFormat.timeZone == ICalParser.defaultTimeZone)
    }

    @Test func customFeedsRequireHTTPSAndUpgradeInPlace() throws {
        #expect(FeedSource.customURL("http://example.org") == nil)
        #expect(FeedSource.customURL("https:///missing") == nil)
        #expect(FeedSource.customURL(" WEBcal://example.org/a.ics ")?.absoluteString == "https://example.org/a.ics")
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let old = FeedSource(
            id: "custom-1", name: "Feed", url: try #require(URL(string: "http://example.org:80/feed?a=1")), kind: .rss,
            category: .news, isCustom: true)
        let settings = AppSettings(defaults: defaults)
        settings.customSources = [old]
        settings.knownSourceIDs = [old.id]
        let updated = AppSettings(defaults: defaults)
        #expect(updated.customSources.first?.id == old.id)
        #expect(updated.customSources.first?.url.absoluteString == "https://example.org/feed?a=1")
        #expect(updated.knownSourceIDs.contains(old.id))
    }
}
