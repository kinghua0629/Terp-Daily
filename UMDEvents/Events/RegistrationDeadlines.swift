import Foundation

/// Dates from https://registrar.umd.edu/calendars/standard-registration-dates-deadlines, for standard-length classes.
/// `RegistrarDates` reads them from there once a day; the list below (checked 2026-12-26) covers a first launch offline.
struct RegistrationDeadline: Codable, Identifiable, Hashable, Sendable {
    enum Kind: Codable, Hashable, Sendable {
        case cancel, dropFullRefund, addDrop, graduation, waitlist, dropWithW
        /// Percent refunded.
        case withdraw(Int)

        static let all: [Kind] = [
            .cancel, .dropFullRefund, .addDrop, .graduation, .waitlist, .dropWithW,
            .withdraw(80), .withdraw(60), .withdraw(40), .withdraw(20), .withdraw(0),
        ]

        /// Stored in settings, so a choice carries over to the next term.
        var key: String {
            switch self {
            case .withdraw(let refund): "withdraw\(refund)"
            default: String(describing: self)
            }
        }

        /// Deadlines that matter to most students. The others start without a reminder.
        var remindsByDefault: Bool { [.cancel, .dropFullRefund, .addDrop, .dropWithW].contains(self) }

        var title: String {
            switch self {
            case .cancel: String(localized: "Last day to cancel registration")
            case .dropFullRefund: String(localized: "Last day to drop a course with a 100% refund")
            case .addDrop: String(localized: "Last day to add or drop classes")
            case .graduation: String(localized: "Last day to apply for graduation")
            case .waitlist: String(localized: "Waitlist check-in ends")
            case .dropWithW: String(localized: "Last day to drop a course with a W")
            case .withdraw(0): String(localized: "Last day to withdraw from all courses")
            case .withdraw(let refund): String(localized: "Last day to withdraw from all courses with a refund (\(refund)%)")
            }
        }

        var note: String? {
            switch self {
            case .cancel: String(localized: "Drops all your courses with a 100% refund.")
            case .dropFullRefund: String(localized: "For dropping some courses while staying registered.")
            case .addDrop: String(localized: "Schedule adjustment ends. Also the last day to drop a course with an 80% refund.")
            case .graduation: String(localized: "For graduating at the end of this semester.")
            case .waitlist: String(localized: "Until then, check in every business day to stay on a waitlist.")
            case .dropWithW: String(localized: "For undergraduates. Graduate students can also drop or change a course until this day.")
            case .withdraw(0): String(localized: "No refund.")
            case .withdraw: nil
            }
        }
    }

    let term: String
    /// "yyyy-MM-dd"
    let day: String
    let kind: Kind

    var id: String { "\(term)|\(kind.key)" }

    /// The day at `hour` on campus.
    func date(hour: Int = 12) -> Date {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        return AcademicTerm.campusCalendar.date(
            from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: hour)) ?? .distantPast
    }

    func daysLeft(now: Date = .now) -> Int {
        let calendar = AcademicTerm.campusCalendar
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: date(hour: 0)).day ?? 0
    }

    static func upcoming(now: Date = .now) -> [RegistrationDeadline] {
        let today = AcademicTerm.day(now)
        return all.filter { $0.day >= today }
    }

    /// The page opens on the current term by default; 447 is its number for Spring 2027.
    static func page(for term: String?) -> URL { term.flatMap { RegistrarDates.current.pages[$0] } ?? bundledPage }

    private static let bundledPage = URL(string: "https://registrar.umd.edu/calendars/standard-registration-dates-deadlines?field_academic_terms_target_id=447")!

    static var all: [RegistrationDeadline] {
        let latest = RegistrarDates.current.deadlines
        return (bundled.filter { latest[$0.term] == nil } + latest.values.flatMap { $0 }).sorted { ($0.day, $0.id) < ($1.day, $1.id) }
    }

    private static let bundled: [RegistrationDeadline] = [
        .init(term: "202701", day: "2027-01-26", kind: .cancel),
        .init(term: "202701", day: "2027-02-02", kind: .dropFullRefund),
        .init(term: "202701", day: "2027-02-09", kind: .addDrop),
        .init(term: "202701", day: "2027-02-09", kind: .graduation),
        .init(term: "202701", day: "2027-02-09", kind: .withdraw(80)),
        .init(term: "202701", day: "2027-02-10", kind: .waitlist),
        .init(term: "202701", day: "2027-02-16", kind: .withdraw(60)),
        .init(term: "202701", day: "2027-02-23", kind: .withdraw(40)),
        .init(term: "202701", day: "2027-03-02", kind: .withdraw(20)),
        .init(term: "202701", day: "2027-04-13", kind: .dropWithW),
        .init(term: "202701", day: "2027-05-11", kind: .withdraw(0)),
    ]
}
