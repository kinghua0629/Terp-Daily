import SwiftUI

/// The top of the All tab: what's next, then events that fit before it. Times are campus time.
struct TodaySection: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppSettings.self) private var settings
    let plan: TodayPlan
    let now: Date
    @State private var transferRoute: WalkRoute?

    private var classTransfer: ClassTransfer? {
        guard let current = plan.current, let next = plan.next,
            current.kind == .classMeeting || current.kind == .exam,
            next.kind == .classMeeting || next.kind == .exam,
            var transfer = ClassTransfer.between(
                fromTitle: current.title, fromEnd: current.end, fromPlace: current.place,
                toTitle: next.title, toStart: next.start, toPlace: next.place),
            transfer.gap <= ClassTransfer.defaultMaxGap
        else { return nil }
        if let transferRoute { transfer.route = transferRoute }
        return transfer
    }

    var body: some View {
        Section {
            if let current = plan.current { TodayItemRow(item: current, now: now) }
            if let transfer = classTransfer { TransferRow(transfer: transfer) }
            if let next = plan.next { TodayItemRow(item: next, now: now) }
            if !plan.suggestions.isEmpty {
                caption.font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).listRowSeparator(.hidden, edges: .bottom)
                ForEach(plan.suggestions) { event in
                    NavigationLink(value: event.id) { row(event) }
                }
            }
        } header: {
            Text("Today")
        }
        .task(id: "\(plan.current?.title ?? "")|\(plan.next?.title ?? "")|\(plan.next?.start.timeIntervalSince1970 ?? 0)") {
            // Drop the previous pair's walk first, so it never shows for the new one.
            transferRoute = nil
            guard let transfer = classTransfer, transfer.route == nil,
                let from = transfer.fromBuilding, let to = transfer.toBuilding
            else { return }
            transferRoute = await CampusWalkRouter.shared.route(from: from, to: to)
        }
    }

    private var caption: Text {
        guard plan.isChecked else { return Text("Upcoming Events") }
        guard let deadline = plan.deadline else { return Text("Fits your day") }
        return Text("Fits before \(deadline.title) at \(deadline.start.formatted(.dateTime.hour().minute().onCampus))")
    }

    private func row(_ event: Article) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(settings.showsOriginalTitles ? event.title : event.listTitle).font(.headline).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            HStack(spacing: 6) {
                if event.hasFreeFood {
                    Image(systemName: "fork.knife").foregroundStyle(.green).accessibilityLabel("Free Food")
                }
                if let start = event.eventStart {
                    Text([TodayItemRow.time(start, until: event.eventEnd, now: now), event.location].compactMap { $0 }.joined(separator: " · "))
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }
}

private struct TodayItemRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let item: TodayPlan.Item
    let now: Date

    var body: some View {
        if let id = item.articleID {
            NavigationLink(value: id) { label }
        } else if let building = item.place.flatMap(CampusBuilding.classroom) {
            NavigationLink(value: CampusMapRoute(buildingID: building.id)) { label }
        } else {
            label
        }
    }

    private var label: some View {
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(.headline).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                Text(detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            }
        } icon: {
            Image(systemName: symbol)
        }
    }

    private var detail: String {
        let time = item.start <= now
            ? String(localized: "Now, until \(item.end.formatted(.dateTime.hour().minute().onCampus))")
            : Self.time(item.start, until: item.end, now: now)
        return [time, item.place].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var symbol: String {
        switch item.kind {
        case .classMeeting: "backpack"
        case .exam: "pencil.and.list.clipboard"
        case .calendar: "calendar"
        case .saved: "bookmark"
        }
    }

    /// Adds the weekday when it isn't today.
    static func time(_ start: Date, until end: Date?, now: Date) -> String {
        let sameDay = AcademicTerm.campusCalendar.isDate(start, inSameDayAs: now)
        guard let end, end > start, end.timeIntervalSince(start) < 86_400 else {
            let style = Date.FormatStyle.dateTime.hour().minute()
            return start.formatted((sameDay ? style : style.weekday(.abbreviated)).onCampus)
        }
        var style = Date.IntervalFormatStyle.interval.hour().minute()
        if !sameDay { style = style.weekday(.abbreviated) }
        style.timeZone = ICalParser.defaultTimeZone
        return (start..<end).formatted(style)
    }
}
