import SwiftUI

@MainActor
struct SectionPreviewView: View {
    let section: ClassSection
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var keepExam = false
    @State private var confirmDiscard = false

    var body: some View {
        let _ = environment.registrarDates
        let preview = SectionPreview(
            section, classes: settings.classes, corrections: settings.examCorrections, keepingExam: keepExam)
        NavigationStack {
            List {
                Section("Proposed Section") {
                    SectionRow(section: section, term: AcademicTerm.all.first { $0.id == section.term })
                }
                if let old = preview.previous {
                    Section("Replaces") {
                        SectionRow(section: old, term: nil)
                        if let correction = settings.examCorrections[old.id] {
                            Toggle("Keep my exam settings", isOn: $keepExam)
                            if !keepExam {
                                Label(
                                    "Replacing this section will remove your exam settings.",
                                    systemImage: "exclamationmark.triangle"
                                )
                                .foregroundStyle(.orange)
                            }
                            if correction.noFinal { Text("No final exam") }
                            if let start = correction.start {
                                Text(start.formatted(.dateTime.month().day().hour().minute().onCampus))
                            }
                            if !correction.room.isEmpty { Text(correction.room) }
                        }
                    }
                }

                Section("Final Exams") {
                    if let exam = preview.exam {
                        Text(Self.time(exam.block))
                        if let place = exam.place { Text(place) }
                        if !exam.hasOwnTime { Text("Estimated time. Confirm in Testudo.").foregroundStyle(.secondary) }
                    } else if preview.noFinal {
                        Text("No final exam")
                    } else {
                        Text("Exam time unknown").foregroundStyle(.secondary)
                    }
                }
                Section {
                    ForEach(preview.findings) { issue in
                        VStack(alignment: .leading, spacing: 4) {
                            if issue.gap < 0 {
                                Label("Time conflict", systemImage: "exclamationmark.circle.fill").foregroundStyle(.red)
                            } else {
                                Label("Gap of \(Int(issue.gap / 60)) min", systemImage: "figure.walk").foregroundStyle(
                                    .orange)
                            }
                            meeting(issue.candidate)
                            meeting(issue.other)
                        }
                    }
                    if preview.findings.isEmpty {
                        Label("No conflicts at known times", systemImage: "checkmark.circle").foregroundStyle(.green)
                    }
                    if !preview.unknown.isEmpty {
                        Text("Some meeting times are unknown for \(preview.unknown.formatted()).").foregroundStyle(
                            .secondary)
                    }
                } header: {
                    Text("Schedule Check")
                } footer: {
                    Text(
                        "Checks your classes and finals for this term. Gaps under 15 minutes are flagged. Saving here only changes your local schedule."
                    )
                }
                Section {
                    Button {
                        if let old = preview.previous, !keepExam, settings.examCorrections[old.id] != nil {
                            confirmDiscard = true
                        } else {
                            save()
                        }
                    } label: {
                        Text(preview.previous == nil ? "Add a Class" : "Replace Section").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .confirmationDialog(
                        "Discard your exam settings?", isPresented: $confirmDiscard, titleVisibility: .visible
                    ) {
                        Button("Replace and Discard Settings", role: .destructive) { save() }
                        Button("Cancel", role: .cancel) {}
                    }
                    .controlSize(.large)
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Section Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func save() {
        settings.addClass(section, keepingExam: keepExam)
        dismiss()
    }

    private func meeting(_ block: Schedule.Block) -> some View {
        Text([block.title, Self.time(block), block.place].compactMap { $0 }.joined(separator: " · ")).font(.subheadline)
    }

    private static func time(_ block: Schedule.Block) -> String {
        var style = Date.IntervalFormatStyle.interval.weekday().month().day().hour().minute()
        style.timeZone = ICalParser.defaultTimeZone
        return (block.start..<block.end).formatted(style)
    }
}
