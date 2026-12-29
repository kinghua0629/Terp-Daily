import Foundation

/// A hypothetical change to the local timetable. Keep the current section out of its own conflict checks.
struct SectionPreview {
    struct Finding: Identifiable {
        let candidate: Schedule.Block
        let other: Schedule.Block
        /// Negative for overlap, zero for touching meetings.
        var gap: TimeInterval { max(candidate.start, other.start).timeIntervalSince(min(candidate.end, other.end)) }
        var id: String { "\(candidate.kind)|\(other.kind)|\(other.title)|\(gap < 0)" }
        var transfer: ClassTransfer? {
            guard gap >= 0 else { return nil }
            return ClassTransfer.between(candidate, other)
        }
    }

    let previous: ClassSection?
    let exam: FinalExam?
    let noFinal: Bool
    let findings: [Finding]
    /// Cross-building transfers with a 15–30 min gap that may still be tight once walking time is resolved.
    let crossBuildingTransfers: [Finding]
    let unknown: [String]

    init(
        _ section: ClassSection, classes: [ClassSection], corrections: [String: ExamCorrection],
        keepingExam: Bool = false
    ) {
        let termClasses = classes.filter { $0.term == section.term }
        let old = termClasses.first { $0.course == section.course }
        previous = old
        let others = termClasses.filter { $0.course != section.course }
        let correction = keepingExam ? old.flatMap { corrections[$0.id] } : nil
        exam = FinalExam(section, correction: correction)
        noFinal = correction?.noFinal == true
        unknown = ([section] + others).filter { $0.meetings.isEmpty || $0.lectureHasNoTime == true }.map(\.course)

        var proposed: [Schedule.Block] = []
        var existing: [Schedule.Block] = []
        if let term = AcademicTerm.all.first(where: { $0.id == section.term }),
            let start = CampusDay.date(section.first ?? term.first),
            let last = CampusDay.date(section.last ?? term.last),
            let end = AcademicTerm.campusCalendar.date(byAdding: .day, value: 1, to: last), start < end
        {
            let window = start..<end
            proposed = Schedule.classBlocks([section], in: window)
            // Include meetings during a manually scheduled exam, even outside the proposed section's dates.
            let lower = min(start, exam?.start ?? start)
            let upper = max(end, exam?.end ?? end)
            existing = Schedule.classBlocks(others, in: lower..<upper)
        }
        if let exam { proposed.append(exam.block) }
        existing += FinalExam.all(for: others, corrections: corrections).map(\.block)

        // Show one example per recurring conflict and the tightest transfer per course.
        var examples: [String: Finding] = [:]
        var widerExamples: [String: Finding] = [:]
        for block in proposed {
            for other in existing
            where block.start < other.end.addingTimeInterval(1800)
                && other.start < block.end.addingTimeInterval(1800)
            {
                let finding = Finding(candidate: block, other: other)
                if finding.gap < 900 {
                    if let seen = examples[finding.id],
                        finding.gap >= 0 ? seen.gap <= finding.gap : seen.candidate.start <= block.start
                    {
                        continue
                    }
                    examples[finding.id] = finding
                } else if let transfer = finding.transfer,
                    let from = transfer.fromBuilding, let to = transfer.toBuilding, from.id != to.id
                {
                    if let seen = widerExamples[finding.id], seen.gap <= finding.gap { continue }
                    widerExamples[finding.id] = finding
                }
            }
        }
        findings = examples.values.sorted { ($0.candidate.start, $0.id) < ($1.candidate.start, $1.id) }
        crossBuildingTransfers = widerExamples.values
            .filter { examples[$0.id] == nil }
            .sorted { ($0.candidate.start, $0.id) < ($1.candidate.start, $1.id) }
    }
}

extension FinalExam {
    var block: Schedule.Block {
        Schedule.Block(start: start, end: end, title: title, url: nil, place: place, kind: .exam)
    }
}
