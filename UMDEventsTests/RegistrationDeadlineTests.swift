import Foundation
import Testing
import UserNotifications

@testable import UMDEvents

@MainActor
struct RegistrationDeadlineTests {
    /// Fri 2026-12-25 13:00 in College Park
    private let now = Date(timeIntervalSince1970: 1_798_221_600)

    private func campus(_ text: String) throws -> Date {
        try #require(ICalParser.parseDate(text, params: ["TZID": "America/New_York"]))
    }

    private func fires(_ request: UNNotificationRequest) throws -> Date {
        let parts = try #require(request.trigger as? UNCalendarNotificationTrigger).dateComponents
        return try #require(parts.calendar?.date(from: parts))
    }

    private func settings() throws -> AppSettings {
        AppSettings(defaults: try #require(UserDefaults(suiteName: "deadlines-\(UUID().uuidString)")))
    }

    @Test func datesFitTheTerm() throws {
        let all = RegistrationDeadline.all
        #expect(Set(all.map(\.id)).count == all.count)
        #expect(all.map(\.day) == all.map(\.day).sorted())
        for deadline in all {
            let term = try #require(AcademicTerm.all.first { $0.id == deadline.term })
            #expect(AcademicTerm.day(deadline.date()) == deadline.day)
            #expect(deadline.day <= term.last)
            #expect(!deadline.kind.title.isEmpty)
        }
        // The day before classes start, and the last day of classes.
        #expect(all.first?.daysLeft(now: try campus("20270127T000000")) == -1)
        #expect(all.last?.day == "2027-05-11")
    }

    @Test func countsDaysOnCampus() throws {
        let first = try #require(RegistrationDeadline.all.first)
        #expect(first.daysLeft(now: try campus("20270125T233000")) == 1)
        #expect(first.daysLeft(now: try campus("20270126T233000")) == 0)
        #expect(RegistrationDeadline.upcoming(now: try campus("20270126T233000")).first == first)
        #expect(RegistrationDeadline.upcoming(now: try campus("20270127T000100")).first?.kind == .dropFullRefund)
    }

    @Test func remindsAheadAndOnTheLastDay() throws {
        let drop = RegistrationDeadline.all.filter { $0.kind == .dropWithW }
        let requests = EventReminders.requests(for: [], lead: 0, deadlines: drop, deadlineLead: 604_800, now: now)
        #expect(requests.map(\.identifier) == ["reminder|deadline|2027-04-13|7", "reminder|deadline|2027-04-13|0"])
        #expect(try requests.map(fires) == [campus("20270406T090000"), campus("20270413T090000")])
        #expect(requests[0].content.userInfo[Notifier.deadlinesKey] != nil)
        #expect(requests[0].content.title != requests[1].content.title)
        let lastDay = try campus("20270413T080000")
        #expect(EventReminders.requests(for: [], lead: 0, deadlines: drop, deadlineLead: 86_400, now: lastDay).count == 1)
        #expect(EventReminders.requests(for: [], lead: 0, deadlines: drop, deadlineLead: 0, now: now).isEmpty)
    }

    @Test func sameDayDeadlinesShareANotification() {
        let february9 = RegistrationDeadline.all.filter { $0.day == "2027-02-09" }
        let requests = EventReminders.requests(for: [], lead: 0, deadlines: february9, deadlineLead: 86_400, now: now)
        #expect(requests.count == 2)
        #expect(requests.first?.content.body.split(separator: "\n").count == 3)
    }

    @Test func remindsStudentsWithClassesUntilTheyChoose() throws {
        let settings = try settings()
        #expect(settings.deadlineLead == 0)
        settings.addClass(ClassSection(course: "CMSC132", number: "0101", term: "202612", instructors: [], meetings: []))
        #expect(settings.deadlineLead == 0)
        settings.addClass(ClassSection(course: "CMSC216", number: "0101", term: "202701", instructors: [], meetings: []))
        #expect(settings.deadlineLead == 86_400)
        settings.deadlineReminderLead = 0
        #expect(settings.deadlineLead == 0)
    }

    @Test func remembersChoices() throws {
        let suite = "deadlines-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        #expect(settings.reminds(.addDrop) && !settings.reminds(.graduation) && !settings.reminds(.withdraw(80)))
        settings.deadlineChoices[RegistrationDeadline.Kind.graduation.key] = true
        settings.deadlineReminderLead = 0
        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.reminds(.graduation))
        #expect(reloaded.deadlineReminderLead == 0)
    }
}
