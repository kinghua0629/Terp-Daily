import SwiftUI

struct RegistrationDeadlinesRoute: Hashable {}

struct RegistrationDeadlinesView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let checked = environment.registrarDates.checked
        let deadlines = RegistrationDeadline.upcoming()
        let terms = AcademicTerm.all.filter { term in deadlines.contains { $0.term == term.id } }
        List {
            Section {
                Picker("Remind Me", selection: Binding(
                    get: { settings.deadlineLead }, set: { settings.deadlineReminderLead = $0 }
                )) {
                    ForEach(ReminderDays.allCases) { Text($0.title).tag($0.rawValue) }
                }
            } footer: {
                Text("Reminders come at 9 a.m., on the day you choose and again on the last day. Tap a bell to pick which deadlines remind you.")
            }

            ForEach(terms) { term in
                Section(term.title) {
                    ForEach(deadlines.filter { $0.term == term.id }) { DeadlineRow(deadline: $0) }
                }
            }
            if deadlines.isEmpty {
                Text("The next term’s dates aren’t posted yet.").foregroundStyle(.secondary)
            }

            Section {
                Link(destination: RegistrationDeadline.page(for: terms.first?.id)) {
                    Label("Registrar’s Dates and Deadlines", systemImage: "safari")
                }
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    if let checked {
                        Text("Read from the Registrar’s website \(checked.formatted(.relative(presentation: .named))). The app checks once a day when it refreshes.")
                    } else {
                        Text("As posted on December 26, 2026. The app couldn’t check the Registrar’s website yet.")
                    }
                    Text("For standard-length classes. 12-week, winter and summer classes have other dates, and refunds depend on your student status. Confirm with the Registrar before you decide.")
                }
            }
        }
        .navigationTitle("Registration Deadlines")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: settings.deadlineReminderLead) { _, _ in sync() }
        .onChange(of: settings.deadlineChoices) { _, _ in sync() }
    }

    private func sync() { Task { await environment.syncReminders() } }
}

private struct DeadlineRow: View {
    @Environment(AppSettings.self) private var settings
    let deadline: RegistrationDeadline

    var body: some View {
        let reminds = settings.reminds(deadline.kind)
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(deadline.date().formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().onCampus))
                    Text(left).foregroundStyle(deadline.daysLeft() <= 7 ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                }
                .font(.subheadline)
                Text(deadline.kind.title).font(.headline)
                if let note = deadline.kind.note {
                    Text(note).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer()
            if settings.deadlineLead > 0 {
                Button {
                    settings.deadlineChoices[deadline.kind.key] = !reminds
                } label: {
                    Image(systemName: reminds ? "bell.fill" : "bell.slash")
                        .foregroundStyle(reminds ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Reminder: \(deadline.kind.title)")
                .accessibilityAddTraits(reminds ? .isSelected : [])
            }
        }
    }

    private var left: String {
        switch deadline.daysLeft() {
        case ...0: String(localized: "Today")
        case 1: String(localized: "Tomorrow")
        case let days: String(localized: "\(days) days left")
        }
    }
}
