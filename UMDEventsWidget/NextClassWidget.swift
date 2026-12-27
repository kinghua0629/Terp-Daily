import SwiftUI
import WidgetKit

struct ClassEntry: TimelineEntry {
    let date: Date
    let items: [ClassAgenda.Item]
    /// No classes were added in the app, as opposed to none coming up.
    var isEmpty = false
}

struct ClassProvider: TimelineProvider {
    private static func stored() -> ClassAgenda? {
        ClassAgenda.file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(ClassAgenda.self, from: $0) }
    }

    func placeholder(in context: Context) -> ClassEntry {
        let start = Date.now.addingTimeInterval(1800)
        return ClassEntry(date: .now, items: [
            .init(title: "CMSC132", start: start, end: start.addingTimeInterval(3000), place: "IRB 0324"),
            .init(title: "MATH141", start: start.addingTimeInterval(7200), end: start.addingTimeInterval(10_200), place: "MTH 0101"),
        ])
    }

    func getSnapshot(in context: Context, completion: @escaping (ClassEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(Self.stored(), at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ClassEntry>) -> Void) {
        let agenda = Self.stored()
        let dates = agenda?.changes(from: .now) ?? [.now]
        // The app writes months ahead, so the next batch comes from the file even if it isn't opened.
        completion(Timeline(entries: dates.map { entry(agenda, at: $0) }, policy: dates.count > 1 ? .atEnd : .never))
    }

    private func entry(_ agenda: ClassAgenda?, at date: Date) -> ClassEntry {
        ClassEntry(date: date, items: agenda?.coming(at: date) ?? [], isEmpty: agenda == nil)
    }
}

struct NextClassView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ClassEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryInline: inline
            case .systemMedium where entry.items.count > 1: list
            default: single
            }
        }
        // Says where the user will be, so a locked iPhone can hide it.
        .privacySensitive()
        .widgetURL(entry.items.first?.url)
        .containerBackground(.background, for: .widget)
    }

    @ViewBuilder private var inline: some View {
        if let item = entry.items.first {
            Label(([item.title, time(item)] + [item.place].compactMap { $0 }).joined(separator: " "), systemImage: symbol(item))
        } else {
            Label("No classes", systemImage: "backpack")
        }
    }

    private var single: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let item = entry.items.first {
                Label(time(item), systemImage: symbol(item))
                    .font(.caption.bold())
                    .foregroundStyle(.red)
                    .widgetAccentable()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(item.title).font(.headline).lineLimit(family == .accessoryRectangular ? 1 : 2)
                if let place = item.place { Text(place).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                if family == .systemSmall, entry.items.count > 1 {
                    Spacer(minLength: 0)
                    Text("Then \(entry.items[1].title), \(time(entry.items[1]))")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            } else {
                Label("Next Class", systemImage: "backpack").font(.caption.bold()).foregroundStyle(.secondary)
                message.font(.subheadline)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(entry.items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: symbol(item)).foregroundStyle(.red).font(.caption).widgetAccentable()
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title).font(.subheadline.weight(.semibold))
                        Text([time(item), item.place].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var message: Text {
        entry.isEmpty ? Text("Add your classes in the app’s settings.") : Text("You have no upcoming classes.")
    }

    private func symbol(_ item: ClassAgenda.Item) -> String { item.isExam ? "pencil.and.list.clipboard" : "backpack" }

    /// Campus time. The day is added when it isn't today, as a date once a weekday could mean two days.
    private func time(_ item: ClassAgenda.Item) -> String {
        var style = Date.FormatStyle.dateTime.hour().minute()
        style.timeZone = ClassAgenda.timeZone
        if item.start <= entry.date { return String(localized: "Until \(item.end.formatted(style))") }
        if !ClassAgenda.calendar.isDate(item.start, inSameDayAs: entry.date) {
            style = item.start.timeIntervalSince(entry.date) < 6 * 86_400 ? style.weekday(.abbreviated) : style.month(.abbreviated).day()
        }
        return item.start.formatted(style)
    }
}

struct NextClassWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ClassAgenda.kind, provider: ClassProvider()) { NextClassView(entry: $0) }
            .configurationDisplayName("Next Class")
            .description("See when and where your next class or final exam is.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}
