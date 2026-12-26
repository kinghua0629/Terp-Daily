import SwiftUI

/// Lets the user replace what the timetable says about one exam. Dates are entered in campus time.
struct ExamEditor: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    let section: ClassSection
    @State private var hasFinal = true
    @State private var setsTime = false
    @State private var start = Date()
    @State private var minutes = 120
    @State private var room = ""

    private static let lengths = [50, 60, 75, 90, 120, 150, 180]

    var body: some View {
        Form {
            Section {
                Toggle("Has a Final Exam", isOn: $hasFinal)
                if hasFinal {
                    TextField("Room, like IRB 0324", text: $room)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }
            }
            if hasFinal {
                Section {
                    Toggle("Set the Time Myself", isOn: $setsTime)
                    if setsTime {
                        DatePicker("Starts", selection: $start)
                        Picker("Length", selection: $minutes) {
                            ForEach(Self.lengths, id: \.self) { Text("\($0) min").tag($0) }
                        }
                    }
                } footer: {
                    Text("Enter what Testudo or your instructor says, in campus time. Reminders, schedule checks and Siri use it.")
                }
            }
            if settings.examCorrections[section.id] != nil {
                Button("Remove My Changes", role: .destructive) {
                    settings.examCorrections[section.id] = nil
                    dismiss()
                }
            }
        }
        .environment(\.timeZone, ICalParser.defaultTimeZone)
        .navigationTitle(Text(verbatim: section.course))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Save Changes", action: save) }
        }
        .onAppear(perform: load)
    }

    private func load() {
        let correction = settings.examCorrections[section.id]
        let estimate = FinalExam(section)
        hasFinal = correction?.noFinal != true
        room = correction?.room ?? ""
        setsTime = correction?.start != nil
        start = correction?.start ?? estimate?.start ?? defaultStart
        if let saved = correction?.minutes, Self.lengths.contains(saved) { minutes = saved }
    }

    /// 10:30 a.m. two days after classes end, when exams usually begin.
    private var defaultStart: Date {
        guard let term = AcademicTerm.all.first(where: { $0.id == section.term }),
              let last = ExamTimetable.Slot(day: term.last, start: 0, end: 0).date(at: 630) else { return .now }
        return AcademicTerm.campusCalendar.date(byAdding: .day, value: 2, to: last) ?? last
    }

    private func save() {
        let correction = ExamCorrection(
            noFinal: !hasFinal, start: hasFinal && setsTime ? start : nil, minutes: minutes,
            room: hasFinal ? ExamCorrection.tidyRoom(room) : "")
        settings.examCorrections[section.id] = correction.isEmpty ? nil : correction
        dismiss()
    }
}
