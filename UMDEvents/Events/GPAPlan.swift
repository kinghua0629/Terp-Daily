import Foundation

/// What-if calculation for GPA-bearing credits only. Use decimal arithmetic before truncating to thousandths.
struct GPAPlan: Codable, Equatable {
    enum Grade: String, Codable, CaseIterable {
        case excluded
        case aPlus = "A+"
        case a = "A"
        case aMinus = "A-"
        case bPlus = "B+"
        case b = "B"
        case bMinus = "B-"
        case cPlus = "C+"
        case c = "C"
        case cMinus = "C-"
        case dPlus = "D+"
        case d = "D"
        case dMinus = "D-"
        case f = "F"

        func points(graduate: Bool) -> Decimal? {
            switch self {
            case .excluded: nil
            case .aPlus, .a: 4
            case .aMinus: 3.7
            case .bPlus: 3.3
            case .b: 3
            case .bMinus: 2.7
            case .cPlus: 2.3
            case .c: 2
            case .cMinus: 1.7
            case .dPlus: graduate ? 0 : 1.3
            case .d: graduate ? 0 : 1
            case .dMinus: graduate ? 0 : 0.7
            case .f: 0
            }
        }
    }

    struct Course: Codable, Equatable, Identifiable {
        var id = UUID()
        var name = ""
        var credits = ""
        var grade = Grade.excluded
    }

    var graduate = false
    var previousGPA = ""
    var previousCredits = ""
    var courses: [Course] = []

    mutating func add(_ sections: [ClassSection]) {
        if courses.count == 1, let row = courses.first, row.name.isEmpty, row.credits.isEmpty, row.grade == .excluded {
            courses.removeAll()
        }
        for section in sections where !courses.contains(where: { $0.name.uppercased() == section.course }) {
            courses.append(Course(name: section.course))
        }
    }

    static func number(_ text: String) -> Decimal? {
        let normalized = text.folding(options: .widthInsensitive, locale: nil).trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: ",", with: ".")
        guard normalized.wholeMatch(of: #/(?:[0-9]{1,5}(?:\.[0-9]{1,4})?|\.[0-9]{1,4})/#) != nil else { return nil }
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }

    struct Result {
        var credits: Decimal = 0
        var semester: Decimal?
        var cumulative: Decimal?
        var invalidCredits = false
        var invalidPrior = false
    }

    var result: Result {
        var result = Result()
        var points: Decimal = 0
        for course in courses {
            guard let value = course.grade.points(graduate: graduate) else { continue }
            guard let credits = Self.number(course.credits), credits > 0 else {
                result.invalidCredits = true
                continue
            }
            result.credits += credits
            points += credits * value
        }
        guard !result.invalidCredits, result.credits > 0 else { return result }
        result.semester = Self.truncate(points / result.credits)
        guard !previousCredits.isEmpty || !previousGPA.isEmpty else { return result }
        guard let previous = Self.number(previousGPA), previous <= 4,
            let credits = Self.number(previousCredits), credits > 0
        else {
            result.invalidPrior = true
            return result
        }
        result.cumulative = Self.truncate((previous * credits + points) / (credits + result.credits))
        return result
    }

    private static func truncate(_ value: Decimal) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, 3, .down)
        return output
    }
}
