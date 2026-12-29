import SwiftUI

struct ClassScheduleView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment
    private let terms = AcademicTerm.current()
    @State private var term = AcademicTerm.current().first { $0.id.hasSuffix("01") || $0.id.hasSuffix("08") }?.id ?? ""
    @State private var text = ""
    @State private var results: [ClassSection] = []
    @State private var message: String?
    @State private var grade: (course: String, average: Double)?
    @State private var isSearching = false
    @State private var candidate: ClassSection?
    @State private var check: ClassCheck?
    @State private var isChecking = false

    var body: some View {
        @Bindable var settings = settings
        // Exam times below can change when these arrive.
        let _ = environment.registrarDates
        Form {
            if !settings.classes.isEmpty {
                Section("My Classes") {
                    ForEach(settings.classes) { section in
                        SectionRow(section: section, term: terms.first { $0.id == section.term })
                    }
                    .onDelete { settings.classes.remove(atOffsets: $0) }
                    if isChecking {
                        HStack {
                            Text("Checking…").foregroundStyle(.secondary)
                            Spacer()
                            ProgressView()
                        }
                    } else {
                        Button("Check for Changes", systemImage: "arrow.triangle.2.circlepath", action: checkForChanges)
                    }
                }
                if let check { ClassCheckResults(check: check, update: update, keep: dismissChange) }

                Section {
                    Toggle("Class Live Activity", systemImage: "platter.filled.top.iphone", isOn: $settings.liveActivitiesEnabled)
                    if settings.liveActivitiesEnabled, !ClassLiveActivityManager.areActivitiesEnabled {
                        Text("Live Activities are turned off for Terp Daily in iOS Settings.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Live Activity")
                } footer: {
                    Text("Shows your current class, time remaining and next classroom on the Lock Screen and Dynamic Island. Moves to the next class by itself and catches up fully when you open the app.")
                }

                Section {
                    ExamRows(classes: settings.classes, corrections: settings.examCorrections)
                    Picker("Remind Me", selection: $settings.examReminderLead) {
                        ForEach(ReminderDays.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                } header: {
                    Text("Final Exams")
                } footer: {
                    Text("Worked out from the Registrar’s timetable, for classes that have a final. You also get a reminder an hour before. Tap a class to enter the confirmed time and room. Confirm the time and room in Testudo, which posts them about six weeks before the semester ends.")
                }
            }

            Section {
                Picker("Term", selection: $term) {
                    ForEach(terms) { Text($0.title).tag($0.id) }
                }
                HStack {
                    TextField("Course, like CMSC132", text: $text)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit(search)
                    if isSearching {
                        ProgressView()
                    } else {
                        Button("Find Sections", systemImage: "magnifyingglass", action: search)
                            .labelStyle(.iconOnly)
                            .disabled(text.isEmpty)
                    }
                }
                if let message { Text(message).foregroundStyle(.secondary) }
            } header: {
                Text("Add a Class")
            } footer: {
                Text("Sections come from umd.io, an unofficial copy of the Schedule of Classes, and from Testudo’s public listing. Only the course and term are sent, and your schedule stays on this iPhone. Use Check for Changes to look for new times and rooms.")
            }

            if !results.isEmpty {
                if let grade, grade.course == results.first?.course {
                    Section {
                        Link(destination: CourseGrades.page(grade.course)) {
                            LabeledContent("Average GPA in \(grade.course)") {
                                Text(grade.average, format: .number.precision(.fractionLength(2)))
                            }
                        }
                    } footer: {
                        Text("From PlanetTerp, a student-run, unofficial site. It covers past semesters and every instructor.")
                    }
                }
                Section("Sections") {
                    ForEach(results) { section in
                        Button { candidate = section } label: {
                            HStack {
                                SectionRow(section: section, term: nil)
                                Spacer()
                                if isAdded(section) {
                                    Image(systemName: "checkmark").foregroundStyle(.tint).accessibilityLabel("Added")
                                }
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .disabled(isAdded(section))
                    }
                }
            }
        }
        .navigationTitle("Class Schedule")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $candidate) { section in
            SectionPreviewView(section: section)
        }
        .onChange(of: term) { _, _ in
            results = []
            grade = nil
            message = nil
        }
        .onChange(of: settings.classes) { _, _ in Task { await environment.syncReminders(allowLiveActivityStart: true) } }
        .onChange(of: settings.examCorrections) { _, _ in Task { await environment.syncReminders(allowLiveActivityStart: true) } }
        .onChange(of: settings.examReminderLead) { _, _ in Task { await environment.syncReminders() } }
        .onChange(of: settings.liveActivitiesEnabled) { _, _ in
            Task { await ClassLiveActivityManager.sync(settings: settings, allowStart: true) }
        }
    }

    private func isAdded(_ section: ClassSection) -> Bool { settings.classes.contains { $0.id == section.id } }

    private func checkForChanges() {
        guard !isChecking else { return }
        check = nil
        isChecking = true
        // Finished terms don't change any more.
        let classes = settings.classes.filter { section in terms.contains { $0.id == section.term } }
        Task {
            check = await ClassCheck.run(classes)
            isChecking = false
        }
    }

    private func update(_ change: ClassCheck.Change) {
        // The class may have been removed since the check.
        settings.classes = settings.classes.map { $0.id == change.id ? change.listed : $0 }
        dismissChange(change)
    }

    private func dismissChange(_ change: ClassCheck.Change) {
        check?.changes.removeAll { $0.id == change.id }
        if check?.foundNothing == true { check = nil }
    }

    private func search() {
        guard !isSearching else { return }
        results = []
        grade = nil
        guard let query = CourseCatalog.query(text) else {
            message = String(localized: "Enter a course code like CMSC132 or CMSC132-0101.")
            return
        }
        message = nil
        isSearching = true
        let term = term
        Task {
            // On its own, so a slow answer doesn't hold up the sections.
            guard let average = await CourseGrades.average(query.course), term == self.term else { return }
            grade = (query.course, average)
        }
        Task {
            defer { isSearching = false }
            do {
                let found = try await CourseCatalog.sections(query, term: term)
                guard term == self.term else { return }
                results = found
                if found.isEmpty { message = String(localized: "No sections found for \(query.course). The term’s classes may not be posted yet.") }
            } catch {
                message = String(localized: "Couldn’t load sections. Try again later.")
            }
        }
    }
}

private struct ClassCheckResults: View {
    let check: ClassCheck
    let update: (ClassCheck.Change) -> Void
    let keep: (ClassCheck.Change) -> Void

    var body: some View {
        Section("Changes") {
            if check.foundNothing {
                Label("No changes found.", systemImage: "checkmark.circle").foregroundStyle(.secondary)
            }
            ForEach(check.changes) { change in
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: "\(change.saved.course)-\(change.saved.number)").font(.headline)
                    meetings("In your schedule", change.saved)
                    meetings("Now listed", change.listed)
                    HStack {
                        Button("Update") { update(change) }.buttonStyle(.borderedProminent)
                        Button("Don’t Update") { keep(change) }.buttonStyle(.bordered)
                    }
                    .controlSize(.small)
                }
            }
            ForEach(check.missing) { section in
                Text("\(section.course)-\(section.number) isn’t listed on umd.io right now. That doesn’t mean it was cancelled. Check Testudo.")
                    .foregroundStyle(.secondary)
            }
            ForEach(check.failed) { section in
                Text("Couldn’t check \(section.course)-\(section.number). Try again later.").foregroundStyle(.secondary)
            }
        }
    }

    private func meetings(_ title: LocalizedStringKey, _ section: ClassSection) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            if section.meetings.isEmpty || section.lectureHasNoTime == true {
                Text("No set meeting time").font(.subheadline)
            }
            ForEach(section.meetings, id: \.self) { meeting in
                Text(verbatim: "\(meeting.days) \(meeting.time) · \(meeting.place)").font(.subheadline)
            }
            if let dates = section.dates { Text(dates).font(.subheadline) }
        }
    }
}

private struct ExamRows: View {
    let classes: [ClassSection]
    let corrections: [String: ExamCorrection]

    var body: some View {
        let exams = FinalExam.all(for: classes, corrections: corrections)
        ForEach(exams) { exam in
            link(to: classes.first { "\($0.term)|\($0.course)" == exam.id }) {
                Text(verbatim: exam.course).font(.headline)
                Text((exam.start..<exam.end).formatted(Self.format)).font(.subheadline)
                if let place = exam.place { Text(place).font(.subheadline) }
                if exam.hasOwnTime { Text("Time set by you").font(.caption).foregroundStyle(.secondary) }
                ForEach(exams.filter(exam.overlaps)) { other in
                    Label("Same time as \(other.course)", systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                }
            }
        }
        if Dictionary(grouping: exams, by: { AcademicTerm.day($0.start) }).values.contains(where: { $0.count > 3 }) {
            Label("You have more than three exams on one day. You can ask your instructors to move one.", systemImage: "exclamationmark.triangle")
                .font(.subheadline)
                .foregroundStyle(.orange)
        }
        ForEach(classes.filter { FinalExam($0, correction: corrections[$0.id]) == nil }) { section in
            link(to: section) {
                Text(verbatim: section.course).font(.headline)
                Text(corrections[section.id]?.noFinal == true ? "No final exam" : "Check Testudo for the exam time")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func link(to section: ClassSection?, @ViewBuilder label: () -> some View) -> some View {
        let label = VStack(alignment: .leading, spacing: 3, content: label)
        return NavigationLink {
            if let section { ExamEditor(section: section) }
        } label: {
            label
        }
    }

    private static var format: Date.IntervalFormatStyle {
        var style = Date.IntervalFormatStyle.interval.weekday(.abbreviated).month(.abbreviated).day().hour().minute()
        style.timeZone = ICalParser.defaultTimeZone
        return style
    }
}

struct SectionRow: View {
    let section: ClassSection
    /// Shown for saved classes, which can be from different terms.
    let term: AcademicTerm?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: "\(section.course)-\(section.number)").font(.headline)
            if let term { Text(term.title).font(.caption).foregroundStyle(.secondary) }
            if !section.instructors.isEmpty {
                Text(section.instructors.formatted()).font(.subheadline).foregroundStyle(.secondary)
            }
            if section.meetings.isEmpty {
                Text("No set meeting time").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(section.meetings, id: \.self) { meeting in
                Text(verbatim: "\(meeting.days) \(meeting.time) · \(meeting.place)").font(.subheadline)
            }
            if let dates = section.dates { Text(dates).font(.subheadline).foregroundStyle(.secondary) }
        }
    }
}

extension ClassSection {
    /// "Jul 12 – Aug 20" for classes that don't run the whole term.
    var dates: String? {
        guard let first = first.flatMap(CampusDay.date), let last = last.flatMap(CampusDay.date), first < last else { return nil }
        var style = Date.IntervalFormatStyle.interval.month(.abbreviated).day()
        style.timeZone = ICalParser.defaultTimeZone
        return (first..<last).formatted(style)
    }
}

extension ClassSection.Meeting {
    var days: String {
        let symbols = Calendar.current.shortWeekdaySymbols
        return weekdays.map { symbols[$0 - 1] }.formatted(.list(type: .and, width: .narrow))
    }

    var time: String {
        var style = Date.IntervalFormatStyle.interval.hour().minute()
        style.timeZone = .gmt
        let midnight = Date(timeIntervalSince1970: 0)
        return (midnight.addingTimeInterval(Double(start) * 60)..<midnight.addingTimeInterval(Double(end) * 60))
            .formatted(style)
    }
}
