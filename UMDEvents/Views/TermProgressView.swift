import SwiftUI

@MainActor
struct TermProgressView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment
    @State private var term = AcademicTerm.current().first ?? AcademicTerm.all[0]

    var body: some View {
        let _ = environment.registrarDates
        let exams = FinalExam.all(for: settings.classes, corrections: settings.examCorrections)
        TimelineView(.everyMinute) { context in
            let now = context.date
            List {
                Picker("Term", selection: $term) {
                    ForEach(AcademicTerm.all) { Text($0.title).tag($0) }
                }
                if let progress = TermProgress(term: term, exams: exams, now: now) {
                    Section {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(progress.fraction, format: .percent.precision(.fractionLength(0)))
                                .font(.largeTitle.bold()).monospacedDigit()
                            ProgressView(value: progress.fraction).accessibilityLabel("Term Progress")
                            HStack {
                                Text(progress.start.formatted(.dateTime.month().day().onCampus))
                                Spacer()
                                Text(progress.last.formatted(.dateTime.month().day().onCampus))
                            }.font(.subheadline).foregroundStyle(.secondary)
                        }.padding(.vertical, 6)
                    } footer: {
                        Text("Based on full calendar days since classes began, including breaks. Finals are separate.")
                    }
                    Section("Key Dates") {
                        milestone("First day of classes", progress.start, now)
                        if let next = progress.nextBreak {
                            if TermProgress.days(from: now, to: next) <= 0 {
                                Label("On break", systemImage: "sun.max")
                            } else {
                                milestone("Next break", next, now)
                            }
                        }
                        milestone("Last day of classes", progress.last, now)
                        if let exam = progress.nextExam {
                            milestone(LocalizedStringKey("Next final"), exam.start, now)
                            Text(exam.title).font(.subheadline)
                            if !exam.hasOwnTime {
                                Text("Estimated time. Confirm in Testudo.").foregroundStyle(.secondary)
                            }
                        } else {
                            Text("No upcoming final with a known time.").foregroundStyle(.secondary)
                        }
                    }
                    NavigationLink {
                        ClassScheduleView()
                    } label: {
                        Label("Class Schedule", systemImage: "graduationcap")
                    }
                }
            }
        }
        .navigationTitle("Term Progress")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func milestone(_ title: LocalizedStringKey, _ date: Date, _ now: Date) -> some View {
        let days = TermProgress.days(from: now, to: date)
        return LabeledContent {
            if days == 0 { Text("Today") }
            if days > 0 { Text("\(days) days left") }
        } label: {
            Text(title)
            Text(date.formatted(.dateTime.weekday().month().day().onCampus))
        }
    }
}
