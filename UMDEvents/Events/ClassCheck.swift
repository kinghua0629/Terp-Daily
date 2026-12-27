import Foundation

/// Compares saved classes with what umd.io lists now. Nothing is replaced until the user agrees.
struct ClassCheck: Sendable {
    struct Change: Identifiable, Equatable, Sendable {
        let saved: ClassSection
        let listed: ClassSection
        var id: String { saved.id }
    }

    var changes: [Change] = []
    /// Not listed. That can be a gap in umd.io, so it is never treated as a cancellation.
    var missing: [ClassSection] = []
    var failed: [ClassSection] = []

    var foundNothing: Bool { changes.isEmpty && missing.isEmpty && failed.isEmpty }

    typealias Lookup = @Sendable (CourseCatalog.Query, String) async throws -> [ClassSection]

    static func run(
        _ classes: [ClassSection], lookup: @escaping Lookup = { try await CourseCatalog.sections($0, term: $1) }
    ) async -> ClassCheck {
        await withTaskGroup(of: (Int, [ClassSection]?).self) { group in
            for (index, section) in classes.enumerated() {
                group.addTask {
                    (index, try? await lookup(.init(course: section.course, number: section.number), section.term))
                }
            }
            var found: [Int: [ClassSection]] = [:]
            for await (index, sections) in group { found[index] = sections }
            var result = ClassCheck()
            for (index, section) in classes.enumerated() { result.add(section, listed: found[index]) }
            return result
        }
    }

    private mutating func add(_ section: ClassSection, listed: [ClassSection]?) {
        guard let listed else { return failed.append(section) }
        // Term, course and number all have to match: the lookup also returns longer section numbers.
        guard var match = listed.first(where: { $0.id == section.id }) else { return missing.append(section) }
        if match.first == nil {
            // The page with the dates may just have failed to load.
            match.first = section.first
            match.last = section.last
        }
        if section.isScheduled(differentlyFrom: match) { changes.append(.init(saved: section, listed: match)) }
    }
}

extension ClassSection {
    /// Times, rooms or dates differ. A new instructor alone isn't worth asking about.
    func isScheduled(differentlyFrom other: ClassSection) -> Bool {
        Set(meetings) != Set(other.meetings) || (lectureHasNoTime == true) != (other.lectureHasNoTime == true)
            || first != other.first || last != other.last
    }
}
