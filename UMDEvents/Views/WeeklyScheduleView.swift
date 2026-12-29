import EventKit
import SwiftData
import SwiftUI

@MainActor
struct WeeklyScheduleView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment
    @Environment(CalendarAccess.self) private var calendar
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(filter: #Predicate<Article> { $0.isSaved && $0.eventStart != nil }) private var saved: [Article]
    @State private var date: Date = .now
    @State private var selected: Date?
    @State private var busy: [Schedule.Block] = []
    @State private var walkRoutes: [String: WalkRoute] = [:]

    var body: some View {
        let _ = environment.registrarDates
        let week = AcademicWeek(
            containing: date, classes: settings.classes, corrections: settings.examCorrections,
            saved: saved, calendarBlocks: busy)
        GeometryReader { proxy in
            if CampusLayout.hasRoomForSidebar(proxy.size, accessibility: typeSize.isAccessibilitySize) {
                HStack(spacing: 0) {
                    ScrollView {
                        controls(week).padding()
                    }
                    .frame(width: CampusLayout.sidebarWidth(proxy.size.width))
                    Divider()
                    agenda(week)
                }
            } else {
                agenda(week, includeControls: true)
            }
        }
        .navigationTitle("Weekly Schedule")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: week.window, initial: true) { _, _ in reload() }
        .onChange(of: calendar.hasCalendarAccess) { _, _ in reload() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { reload() } }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in reload() }
        .task(id: "\(week.window.lowerBound.timeIntervalSince1970)|\(settings.classes.count)|\(settings.examCorrections.count)") {
            let transfers = week.days.flatMap { Array(ClassTransfer.consecutive(from: $0.entries).values) }
            walkRoutes = await CampusWalkRouter.shared.resolve(transfers)
        }
    }

    private func controls(_ week: AcademicWeek) -> some View {
        VStack(spacing: 12) {
            weekHeader(week)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout())
            layout {
                Button("Full Week") { selected = nil }.disabled(selected == nil)
                if !typeSize.isAccessibilitySize { Spacer() }
                Text("Maryland time").foregroundStyle(.secondary)
                if !typeSize.isAccessibilitySize { Spacer() }
                Button("Today") {
                    date = .now
                    selected = AcademicTerm.campusCalendar.startOfDay(for: date)
                }
            }.font(.subheadline).buttonStyle(.borderless)
        }
    }

    private func agenda(_ week: AcademicWeek, includeControls: Bool = false) -> some View {
        List {
            if includeControls {
                Section { controls(week) }
            }
            let visible = week.days.filter { selected == nil ? !$0.entries.isEmpty : $0.id == selected }
            if visible.isEmpty {
                ContentUnavailableView("Nothing scheduled this week", systemImage: "calendar")
            }
            ForEach(visible) { day in
                let transfers = ClassTransfer.consecutive(from: day.entries)
                Section {
                    if day.entries.isEmpty { Text("No plans").foregroundStyle(.secondary) }
                    ForEach(Array(day.entries.enumerated()), id: \.offset) { index, entry in
                        WeekEntryRow(entry: entry)
                        if let raw = transfers[index] {
                            TransferRow(transfer: resolved(raw))
                        }
                    }
                } header: {
                    Text(day.id.formatted(.dateTime.weekday(.wide).month().day().onCampus))
                }
            }
            Section {
                NavigationLink {
                    ClassScheduleView()
                } label: {
                    Label("Class Schedule", systemImage: "graduationcap")
                }
                if !calendar.hasCalendarAccess {
                    Button("Check My Schedule", systemImage: "calendar.badge.plus") { Task { await calendar.enable() } }
                        .disabled(calendar.requesting)
                }
            } footer: {
                Text(
                    "Includes saved events and standard registration deadlines. Bookmarks don’t block time. Confirm estimated exam times in Testudo."
                )
            }
        }
    }

    private func reload() {
        busy = calendar.busyBlocks(in: AcademicWeek.range(containing: date))
    }

    private func resolved(_ transfer: ClassTransfer) -> ClassTransfer {
        var copy = transfer
        if let route = walkRoutes[transfer.id] { copy.route = route }
        return copy
    }

    private var datePicker: some View {
        DatePicker(
            "Jump to date",
            selection: Binding(
                get: { date },
                set: {
                    date = $0
                    selected = AcademicTerm.campusCalendar.startOfDay(for: $0)
                }), displayedComponents: .date
        )
        .environment(\.timeZone, ICalParser.defaultTimeZone)
        // Keep the localized compact date within the row. The selected day also appears in the agenda.
        .labelsHidden()
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .fixedSize()
    }

    private func weekNavigation(inline: Bool) -> some View {
        HStack(spacing: 12) {
            Button {
                shift(-7)
            } label: {
                Label("Previous week", systemImage: "chevron.left").frame(minWidth: 44, minHeight: 44)
            }
            if inline { datePicker } else { Spacer() }
            Button {
                shift(7)
            } label: {
                Label("Next week", systemImage: "chevron.right").frame(minWidth: 44, minHeight: 44)
            }
        }.labelStyle(.iconOnly).buttonStyle(.borderless)
    }

    private func weekHeader(_ week: AcademicWeek) -> some View {
        let showHours = !typeSize.isAccessibilitySize && week.days.contains { $0.entries.contains { !$0.allDay } }
        return VStack(spacing: 12) {
            ViewThatFits(in: .horizontal) {
                if typeSize < .xxLarge {
                    weekNavigation(inline: true).fixedSize(horizontal: true, vertical: false)
                }
                VStack {
                    datePicker
                    weekNavigation(inline: false)
                }
            }
            .frame(maxWidth: .infinity)
            ScrollView(.horizontal) {
                VStack(spacing: 12) {
                    HStack(spacing: 0) {
                        ForEach(week.days) { day in
                            let active = selected == day.id
                            let today = AcademicTerm.campusCalendar.isDate(day.id, inSameDayAs: .now)
                            Button {
                                selected = active ? nil : day.id
                                date = day.id
                            } label: {
                                VStack(spacing: 6) {
                                    Text(day.id.formatted(.dateTime.weekday(.narrow).onCampus)).font(.caption)
                                    Text(verbatim: String(AcademicTerm.campusCalendar.component(.day, from: day.id)))
                                        .font(
                                            .headline)
                                    Circle().frame(width: 5, height: 5).opacity(day.entries.isEmpty ? 0 : 1)
                                }
                                .frame(minWidth: 36, maxWidth: .infinity).padding(.vertical, 8)
                                .foregroundStyle(active ? Color.white : today ? Color.accentColor : Color.primary)
                                .background(active ? Color.accentColor : Color.clear, in: .capsule)
                            }
                            .accessibilityLabel(day.id.formatted(.dateTime.weekday(.wide).month().day().onCampus))
                            .accessibilityValue(
                                day.entries.isEmpty ? Text("No plans") : Text(day.entries.count, format: .number)
                            )
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }.buttonStyle(.plain).dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        .padding(.leading, showHours ? 34 : 0)
                    if showHours {
                        WeekTimeline(week: week, selected: selected)
                    }
                }
                .containerRelativeFrame(.horizontal) { length, _ in
                    CampusLayout.weekWidth(available: length, timeline: showHours)
                }
            }.scrollBounceBehavior(.basedOnSize)
        }.padding(.vertical, 4)
    }

    private func shift(_ days: Int) {
        if let next = AcademicTerm.campusCalendar.date(byAdding: .day, value: days, to: date) {
            date = next
            selected = nil
        }
    }
}

@MainActor
private struct WeekEntryRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let entry: AcademicWeek.Entry

    var body: some View {
        if let id = entry.articleID {
            NavigationLink(value: id) { label }
        } else if entry.kind == .deadline {
            NavigationLink(value: RegistrationDeadlinesRoute()) { label }
        } else if let building = entry.place.flatMap(CampusBuilding.classroom) {
            NavigationLink(value: CampusMapRoute(buildingID: building.id)) { label }
        } else {
            label
        }
    }

    private var label: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: entry.appearance.0).foregroundStyle(entry.appearance.1).frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title).font(.headline)
                if entry.kind != .deadline {
                    let layout =
                        typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                    layout {
                        if entry.allDay { Text("All day") } else { Text(time) }
                        if entry.estimated { Text("Estimated").foregroundStyle(.secondary) }
                    }.font(.subheadline)
                } else {
                    Text("Registration Deadlines").font(.caption).foregroundStyle(.secondary)
                }
                if let place = entry.place, !place.isEmpty {
                    Text(place).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }.padding(.vertical, 3)
    }

    private var time: String {
        var format = Date.IntervalFormatStyle.interval.hour().minute()
        if !AcademicTerm.campusCalendar.isDate(entry.start, inSameDayAs: entry.end) {
            format = format.month().day()
        }
        format.timeZone = ICalParser.defaultTimeZone
        return (entry.start..<entry.end).formatted(format)
    }

}

@MainActor
struct TransferRow: View {
    let transfer: ClassTransfer

    var body: some View {
        if let building = transfer.toBuilding {
            NavigationLink(value: CampusMapRoute(buildingID: building.id)) { content }
        } else {
            content
        }
    }

    private var content: some View {
        HStack(spacing: 8) {
            Image(
                systemName: transfer.tightness == .insufficient
                    ? "exclamationmark.triangle.fill" : "figure.walk"
            )
            .foregroundStyle(color)
            .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(transfer.summaryText)
                    .font(.caption.weight(transfer.isTight ? .semibold : .regular))
                    .foregroundStyle(transfer.isTight ? color : .secondary)
                if let from = transfer.fromBuilding, let to = transfer.toBuilding, from.id != to.id {
                    Text(verbatim: "\(from.code.isEmpty ? from.name : from.code) → \(to.code.isEmpty ? to.name : to.code)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var color: Color {
        switch transfer.tightness {
        case .insufficient: .red
        case .tight: .orange
        case .comfortable: .secondary
        }
    }
}

extension AcademicWeek.Entry {
    fileprivate var appearance: (String, Color) {
        switch kind {
        case .meeting: ("graduationcap.fill", .blue)
        case .exam: ("pencil.and.list.clipboard", .red)
        case .event: ("bookmark.fill", .purple)
        case .deadline: ("flag.fill", .orange)
        case .calendar: ("calendar", .green)
        }
    }
}

/// Compact, time-proportional overview. All entries have full labels in the accessible agenda.
@MainActor
private struct WeekTimeline: View {
    let week: AcademicWeek
    let selected: Date?

    var body: some View {
        let calendar = AcademicTerm.campusCalendar
        let slots = week.days.enumerated().flatMap { index, day in
            day.entries.filter { !$0.allDay }.map { entry in
                (index, entry.hours(on: day.id, calendar: calendar), entry.appearance.1)
            }
        }
        let first = floor(slots.map { $0.1.lowerBound }.min() ?? 0)
        let last = ceil(slots.map { $0.1.upperBound }.max() ?? 24)
        let strideSize = max(1, ceil((last - first) / 4))
        Canvas { context, size in
            let width = (size.width - 34) / 7
            let scale = (size.height - 12) / max(1, last - first)
            let y = { (hour: Double) in 6 + (hour - first) * scale }
            if let selected, let day = week.days.firstIndex(where: { $0.id == selected }) {
                let rect = CGRect(x: 34 + CGFloat(day) * width, y: 0, width: width, height: size.height)
                context.fill(Path(roundedRect: rect, cornerRadius: 5), with: .color(.accentColor.opacity(0.09)))
            }
            for hour in stride(from: first, through: last, by: strideSize) {
                let label = Text(verbatim: String(format: "%02d:00", Int(hour))).font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                context.draw(label, at: CGPoint(x: 0, y: y(hour)), anchor: .leading)
                let rule = CGRect(x: 34, y: y(hour), width: size.width - 34, height: 0.5)
                context.fill(Path(rule), with: .color(.secondary.opacity(0.3)))
            }
            for (index, hours, color) in slots {
                let rect = CGRect(
                    x: 37 + CGFloat(index) * width, y: y(hours.lowerBound),
                    width: max(1, width - 6), height: max(3, (hours.upperBound - hours.lowerBound) * scale))
                context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(color.opacity(0.72)))
            }
        }
        .frame(height: 128)
        .dynamicTypeSize(.medium)
        .accessibilityHidden(true)
    }
}
