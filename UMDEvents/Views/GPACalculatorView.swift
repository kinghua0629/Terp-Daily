import SwiftUI

@MainActor
struct GPACalculatorView: View {
    @Environment(AppSettings.self) private var settings
    @State private var confirmReset = false
    private enum Field: Hashable {
        case priorGPA, priorCredits
        case course(UUID)
        case credits(UUID)
    }
    @FocusState private var editing: Field?

    var body: some View {
        @Bindable var settings = settings
        let result = settings.gpaPlan.result
        Form {
            Section {
                Picker("Program", selection: $settings.gpaPlan.graduate) {
                    Text("Undergraduate").tag(false)
                    Text("Graduate").tag(true)
                }.pickerStyle(.segmented)
                LabeledContent("Semester GPA") { score(result.semester) }
                LabeledContent("Cumulative GPA") { score(result.cumulative) }
                if result.semester != nil {
                    LabeledContent("Graded credits") { Text(result.credits, format: .number) }
                }
                if result.invalidCredits {
                    Text("Enter positive credits for each graded course.").foregroundStyle(.red)
                }
            } footer: {
                Text(
                    "Choose a grade and enter credits to include a course. Estimates are truncated to three decimal places."
                )
            }

            Section {
                field(.priorGPA, "Previous GPA", $settings.gpaPlan.previousGPA)
                field(.priorCredits, "Previous GPA credits", $settings.gpaPlan.previousCredits)
                if result.invalidPrior {
                    Text("Enter a GPA from 0 to 4 and positive prior credits.").foregroundStyle(.red)
                }
            } header: {
                Text("Previous terms (optional)")
            }

            Section("Courses") {
                ForEach($settings.gpaPlan.courses) { $course in
                    VStack(spacing: 8) {
                        TextField("Course name", text: $course.name)
                            .textInputAutocapitalization(.characters).autocorrectionDisabled().focused(
                                $editing, equals: .course(course.id))
                        HStack {
                            TextField("Credits", text: $course.credits)
                                .keyboardType(.decimalPad).focused($editing, equals: .credits(course.id))
                                .accessibilityLabel("Credits")
                            Picker("Grade", selection: $course.grade) {
                                ForEach(GPAPlan.Grade.allCases, id: \.self) { grade in
                                    if grade == .excluded {
                                        Text("Excluded").tag(grade)
                                    } else {
                                        Text(verbatim: grade.rawValue).tag(grade)
                                    }
                                }
                            }.pickerStyle(.menu).labelsHidden().fixedSize()
                        }
                    }.padding(.vertical, 4)
                }.onDelete { settings.gpaPlan.courses.remove(atOffsets: $0) }
                Button("Add Course", systemImage: "plus") { settings.gpaPlan.courses.append(.init()) }
                if !settings.classes.isEmpty {
                    Menu("Import from Class Schedule", systemImage: "graduationcap") {
                        ForEach(AcademicTerm.all.filter { term in settings.classes.contains { $0.term == term.id } }) {
                            term in
                            Button(term.title) {
                                settings.gpaPlan.add(settings.classes.filter { $0.term == term.id })
                            }
                        }
                    }
                }
            }

            Section {
                Link(
                    "UMD GPA rules",
                    destination: URL(string: "https://registrar.umd.edu/grades-records/grades/gpa-calculation")!)
                Button("Clear Calculation", role: .destructive) { confirmReset = true }
                    .confirmationDialog("Clear Calculation", isPresented: $confirmReset) {
                        Button("Clear Calculation", role: .destructive) {
                            settings.gpaPlan = GPAPlan(courses: [.init()])
                        }
                    }
            } footer: {
                Text(
                    "Include only GPA-bearing courses. Repeat and course eligibility rules aren’t applied automatically. This estimate stays on this iPhone."
                )
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("GPA Calculator")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { editing = nil }
            }
        }
    }

    private func score(_ value: Decimal?) -> some View {
        Text(value?.formatted(.number.precision(.fractionLength(3))) ?? "—")
            .font(.title2.bold()).monospacedDigit().foregroundStyle(.primary)
    }

    private func field(_ id: Field, _ title: LocalizedStringKey, _ value: Binding<String>) -> some View {
        LabeledContent(title) {
            TextField(title, text: value, prompt: Text(verbatim: "—")).labelsHidden().multilineTextAlignment(.trailing)
                .keyboardType(.decimalPad).focused($editing, equals: id)
        }
        .contentShape(.rect)
        .onTapGesture { editing = id }
    }
}
