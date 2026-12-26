import Foundation
import Testing

@testable import UMDEvents

struct ClassCheckTests {
    private func section(_ course: String, number: String = "0101", term: String = "202701", start: Int = 660,
                         place: String = "IRB 0324", instructor: String = "A") -> ClassSection {
        ClassSection(course: course, number: number, term: term, instructors: [instructor],
                     meetings: [.init(weekdays: [2, 4], start: start, end: start + 50, place: place)])
    }

    @Test func findsMovedClassesOnly() async {
        let saved = [section("CMSC132"), section("CMSC216"), section("MATH141"), section("HIST200")]
        let check = await ClassCheck.run(saved) { query, term in
            #expect(term == "202701")
            switch query.course {
            case "CMSC132": return [section("CMSC132", start: 720)]
            case "CMSC216": return [section("CMSC216", place: "ESJ 0202")]
            case "MATH141": return [section("MATH141", instructor: "B")]
            default: return [section("HIST200")]
            }
        }
        #expect(check.changes.map(\.saved.course) == ["CMSC132", "CMSC216"])
        #expect(check.changes.first?.listed.meetings.first?.start == 720)
        #expect(check.missing.isEmpty && check.failed.isEmpty)
    }

    @Test func failuresAndGapsAreNotChanges() async {
        let saved = [section("CMSC132"), section("CMSC216"), section("MATH141", number: "010")]
        let check = await ClassCheck.run(saved) { query, _ in
            switch query.course {
            case "CMSC132": throw URLError(.timedOut)
            case "CMSC216": return []
            // The lookup matches by prefix, so other sections come back too.
            default: return [section("MATH141", number: "0101", start: 900), section("MATH141", number: "010", term: "202708", start: 900)]
            }
        }
        #expect(check.changes.isEmpty)
        #expect(check.failed.map(\.course) == ["CMSC132"])
        #expect(check.missing.map(\.course) == ["CMSC216", "MATH141"])
        #expect(!check.foundNothing)
        #expect(await ClassCheck.run([]) { _, _ in [] }.foundNothing)
    }

    @Test func losingTheLectureTimeIsAChange() {
        var listed = section("CMSC132")
        #expect(!section("CMSC132").isScheduled(differentlyFrom: listed))
        listed.lectureHasNoTime = false
        #expect(!section("CMSC132").isScheduled(differentlyFrom: listed))
        listed.lectureHasNoTime = true
        #expect(section("CMSC132").isScheduled(differentlyFrom: listed))
    }
}
