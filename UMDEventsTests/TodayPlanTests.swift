import Foundation
import Testing

@testable import UMDEvents

@MainActor
struct TodayPlanTests {
    /// Campus time on Wed 2027-02-03 unless a day is given.
    private func at(_ time: String, _ day: String = "20270203") throws -> Date {
        try #require(ICalParser.parseDate("\(day)T\(time)00", params: ["TZID": "America/New_York"]))
    }

    private func event(_ title: String, _ start: Date, _ end: Date?, saved: Bool = false) throws -> Article {
        let source = try #require(DefaultSources.all.first { $0.category == .events })
        let article = Article(
            item: FetchedItem(sourceID: source.id, guid: title, title: title, link: URL(string: "https://terplink.umd.edu/event/\(title.count)"),
                              summary: "", eventStart: start, eventEnd: end),
            source: source, now: start.addingTimeInterval(-86_400))
        article.isSaved = saved
        return article
    }

    private func section(_ course: String, _ start: Int, _ end: Int, days: [Int] = [2, 4, 6]) -> ClassSection {
        ClassSection(course: course, number: "0101", term: "202701", instructors: [],
                     meetings: [.init(weekdays: days, start: start, end: end, place: "IRB 0324")])
    }

    private func schedule(_ sections: [ClassSection], extra: [Schedule.Block] = [], around now: Date) -> Schedule {
        let window = now.addingTimeInterval(-86_400)..<now.addingTimeInterval(5 * 86_400)
        return Schedule(window: window, blocks: Schedule.classBlocks(sections, in: window) + extra)
    }

    /// 11:00–11:50 and 13:00–13:50
    private var classes: [ClassSection] { [section("CMSC132", 660, 710), section("MATH141", 780, 830)] }

    @Test func keepsABufferOnBothSides() throws {
        let now = try at("1130")
        let events = try [
            event("Lunch", at("1200"), at("1245")), event("Long Lunch", at("1200"), at("1255")),
            event("Exact", at("1200"), at("1250")), event("Too Soon", at("1155"), at("1230")),
            event("During Class", at("1310"), at("1330")), event("Later", at("1500"), at("1600")),
        ]
        let plan = TodayPlan(articles: events, schedule: schedule(classes, around: now), now: now)
        #expect(plan.current?.title == "CMSC132")
        #expect(plan.next?.title == "MATH141" && plan.next?.kind == .classMeeting)
        #expect(plan.suggestions.map(\.title) == ["Exact", "Lunch"])
    }

    @Test func leavesOutWhatCannotBeGuaranteed() throws {
        let now = try at("1000", "20270204")
        let cancelled = try event("Cancelled", at("1100", "20270204"), at("1130", "20270204"))
        cancelled.isCancelled = true
        let allDay = try event("All Day", at("1100", "20270204"), at("1130", "20270204"))
        allDay.isAllDay = true
        let open = try event("No End", at("1100", "20270204"), nil)
        let started = try event("Started", at("0930", "20270204"), at("1130", "20270204"))
        let fine = try event("Fine", at("1100", "20270204"), at("1130", "20270204"))
        let plan = TodayPlan(articles: [cancelled, allDay, open, started, fine], schedule: schedule(classes, around: now), now: now)
        #expect(plan.suggestions.map(\.title) == ["Fine"])
    }

    @Test func backToBackClassesLeaveNoGap() throws {
        let now = try at("1130")
        let next = section("HIST200", 710, 760)
        let plan = TodayPlan(articles: [try event("Lunch", at("1200"), at("1230"))],
                             schedule: schedule([classes[0], next], around: now), now: now)
        #expect(plan.next?.title == "HIST200")
        #expect(plan.suggestions.isEmpty)
    }

    @Test func overlappingCalendarEntriesBlock() throws {
        let now = try at("1155")
        let meeting = Schedule.Block(start: try at("1130"), end: try at("1230"), title: "Advising", url: nil)
        let events = try [event("Lunch", at("1200"), at("1245")), event("Coffee", at("1240"), at("1250"))]
        let plan = TodayPlan(articles: events, schedule: schedule(classes, extra: [meeting], around: now), now: now)
        #expect(plan.current?.kind == .calendar)
        #expect(plan.suggestions.map(\.title) == ["Coffee"])
    }

    @Test func afterTheLastClassTheEveningIsFree() throws {
        let now = try at("1400")
        let events = try [event("Movie", at("1900"), at("2100")), event("Tomorrow", at("1000", "20270204"), at("1100", "20270204"))]
        let plan = TodayPlan(articles: events, schedule: schedule(classes, around: now), now: now)
        #expect(plan.current == nil && plan.next == nil && plan.deadline == nil)
        #expect(plan.suggestions.map(\.title) == ["Movie"])
        // On Thursday evening, Friday's class is next, but it doesn't limit the evening.
        let thursday = try at("2000", "20270204")
        let evening = TodayPlan(articles: [], schedule: schedule(classes, around: thursday), now: thursday)
        #expect(evening.next?.title == "CMSC132" && evening.deadline == nil)
    }

    @Test func bookmarksAreShownButDoNotBlock() throws {
        let now = try at("0900")
        let events = try [event("Saved", at("0930"), at("1030"), saved: true), event("Talk", at("0940"), at("1010"))]
        let plan = TodayPlan(articles: events, schedule: schedule(classes, around: now), now: now)
        #expect(plan.next?.kind == .saved && plan.next?.articleID == events[0].id)
        #expect(plan.deadline?.title == "CMSC132")
        #expect(plan.suggestions.map(\.title) == ["Talk"])
        // Once it's in the calendar it blocks, and is still listed as the event.
        let entry = Schedule.Block(start: try at("0930"), end: try at("1030"), title: "Copy", url: events[0].link)
        let added = TodayPlan(articles: events, schedule: schedule(classes, extra: [entry], around: now), now: now)
        #expect(added.next?.title == "Saved")
        #expect(added.suggestions.isEmpty)
    }

    @Test func campusDaysHoldAcrossMidnightAndDaylightSaving() throws {
        // 23:30 on campus is already the next day in UTC.
        let late = try at("2330")
        let night = try event("Night", at("2345"), at("2355"))
        let morning = try event("Morning", at("0900", "20270204"), at("1000", "20270204"))
        #expect(TodayPlan(articles: [night, morning], schedule: schedule([], around: late), now: late).suggestions.map(\.title) == ["Night"])
        // Clocks go forward on Sun 2027-03-14 at 2 a.m., so 1:30 to 3:30 is one hour.
        let now = try at("0100", "20270314")
        let block = Schedule.Block(start: try at("0330", "20270314"), end: try at("0400", "20270314"), title: "Shift", url: nil)
        let events = try [event("Fits", at("0130", "20270314"), at("0315", "20270314")),
                          event("Late", at("0130", "20270314"), at("0325", "20270314")),
                          event("Evening", at("2300", "20270314"), at("2330", "20270314"))]
        #expect(TodayPlan(articles: events, schedule: schedule([], extra: [block], around: now), now: now).suggestions.map(\.title) == ["Fits"])
        let after = try at("0500", "20270314")
        #expect(TodayPlan(articles: events, schedule: schedule([], around: after), now: after).suggestions.map(\.title) == ["Evening"])
    }

    @Test func offersTheNextEventsWithoutASchedule() throws {
        let now = try at("1000")
        let events = try (1...4).map { try event("Event \($0)", now.addingTimeInterval(Double($0) * 40_000), nil) }
        let plan = TodayPlan(articles: events.shuffled(), schedule: nil, now: now)
        #expect(!plan.isChecked)
        #expect(plan.suggestions.map(\.title) == ["Event 1", "Event 2", "Event 3"])
        #expect(TodayPlan(articles: [], schedule: nil, now: now).isEmpty)
    }

    @Test func siriGivesTheSameAnswer() throws {
        let now = try at("1130")
        let events = try [event("Lunch", at("1200"), at("1245")), event("Long Lunch", at("1200"), at("1255"))]
        let free = CampusAnswers.beforeNextClass(events, schedule: schedule(classes, around: now), disabled: [], now: now)
        #expect(free.rows.map(\.title) == ["Lunch"])
        #expect(free.text.contains("MATH141") && free.text.contains("Lunch") && !free.text.contains("Long"))
        let none = CampusAnswers.beforeNextClass(events, schedule: schedule(classes, around: now), disabled: [events[0].sourceID], now: now)
        #expect(none.rows.isEmpty && none.text.contains("MATH141"))
        #expect(CampusAnswers.beforeNextClass(events, schedule: nil, disabled: [], now: now).rows.count == 2)
    }
}
