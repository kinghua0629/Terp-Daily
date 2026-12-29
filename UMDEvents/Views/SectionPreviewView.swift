import SwiftUI

@MainActor
struct SectionPreviewView: View {
    let section: ClassSection
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var keepExam = false
    @State private var confirmDiscard = false
    @State private var walkRoutes: [String: WalkRoute] = [:]

    var body: some View {
        let _ = environment.registrarDates
        let preview = SectionPreview(
            section, classes: settings.classes, corrections: settings.examCorrections, keepingExam: keepExam)
        let extraTight = preview.crossBuildingTransfers.filter { finding in
            guard var transfer = finding.transfer else { return false }
            transfer.route = walkRoutes[transfer.id]
            return transfer.route != nil && transfer.isTight
        }
        let displayedFindings = (preview.findings + extraTight)
            .sorted { ($0.candidate.start, $0.id) < ($1.candidate.start, $1.id) }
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
                    ForEach(displayedFindings) { issue in
                        VStack(alignment: .leading, spacing: 4) {
                            if issue.gap < 0 {
                                Label("Time conflict", systemImage: "exclamationmark.circle.fill").foregroundStyle(.red)
                            } else if let raw = issue.transfer {
                                let transfer = resolved(raw)
                                Label(
                                    transfer.summaryText,
                                    systemImage: transfer.tightness == .insufficient
                                        ? "exclamationmark.triangle.fill" : "figure.walk"
                                )
                                .foregroundStyle(
                                    transfer.tightness == .insufficient
                                        ? .red : transfer.isTight ? .orange : .secondary)
                            } else {
                                Label("Gap of \(Int(issue.gap / 60)) min", systemImage: "figure.walk").foregroundStyle(
                                    .orange)
                            }
                            meeting(issue.candidate)
                            meeting(issue.other)
                        }
                    }
                    if displayedFindings.isEmpty {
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
                        "Checks your classes, finals and walking times between known campus buildings for this term. Saving here only changes your local schedule."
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
            .task(id: "\(section.id)|\(keepExam)") {
                let transfers = (preview.findings + preview.crossBuildingTransfers).compactMap(\.transfer)
                walkRoutes = await CampusWalkRouter.shared.resolve(transfers)
            }
        }
    }

    private func resolved(_ transfer: ClassTransfer) -> ClassTransfer {
        var copy = transfer
        if let route = walkRoutes[transfer.id] { copy.route = route }
        return copy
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
