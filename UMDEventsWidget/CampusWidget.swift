import AppIntents
import SwiftUI
import WidgetKit

enum AgendaContent: String, AppEnum {
    case event, freeFood, news

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Widget Content"
    static let caseDisplayRepresentations: [AgendaContent: DisplayRepresentation] = [
        .event: "Next Event", .freeFood: "Free Food", .news: "Campus News",
    ]
}

/// Shown by "Edit Widget". Widgets added before this existed keep the next event.
struct AgendaIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Widget Content"
    static let description = IntentDescription("Choose what the widget shows.")

    @Parameter(title: "Show", default: .event) var content: AgendaContent
}

struct AgendaEntry: TimelineEntry {
    let date: Date
    var content = AgendaContent.event
    let event: CampusSnapshot.Event?
    var headlines: [CampusSnapshot.Story] = []
    /// Nothing was downloaded yet, as opposed to nothing matching the choice.
    var isEmpty = false

    var news: CampusSnapshot.Story? { headlines.first }
}

struct AgendaProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> AgendaEntry {
        AgendaEntry(
            date: .now,
            event: .init(
                story: .init(id: "sample", title: "Student Organization Fair"),
                start: .now.addingTimeInterval(3600), location: "STAMP", freeFood: true),
            headlines: [.init(id: "sample", title: "Campus news")])
    }

    private func stored() -> CampusSnapshot {
        guard let file = CampusSnapshot.file, let data = try? Data(contentsOf: file),
            let value = try? JSONDecoder().decode(CampusSnapshot.self, from: data)
        else {
            return CampusSnapshot(events: [], news: nil)
        }
        return value
    }

    private func entry(_ value: CampusSnapshot, content: AgendaContent, at date: Date) -> AgendaEntry {
        AgendaEntry(
            date: date, content: content,
            event: content == .news ? nil : value.next(at: date, freeFoodOnly: content == .freeFood),
            headlines: value.headlines, isEmpty: value.isEmpty)
    }

    func snapshot(for configuration: AgendaIntent, in context: Context) async -> AgendaEntry {
        context.isPreview ? placeholder(in: context) : entry(stored(), content: configuration.content, at: .now)
    }

    func timeline(for configuration: AgendaIntent, in context: Context) async -> Timeline<AgendaEntry> {
        let value = stored(), content = configuration.content, now = Date()
        // Headlines only change when the app writes a new snapshot, which reloads the widget.
        let dates = content == .news ? [now] : value.changes(from: now, freeFoodOnly: content == .freeFood)
        return Timeline(entries: dates.map { entry(value, content: content, at: $0) }, policy: .never)
    }
}

struct CampusWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AgendaEntry

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                if entry.isEmpty {
                    Text("Terp Daily").font(.headline)
                    Text("Open the app to refresh campus updates.").font(.caption)
                } else if entry.content == .news, family == .systemMedium {
                    headlineList
                } else if let event = entry.event {
                    HStack {
                        Text(event.start.formatted(event.timeFormat(at: entry.date)))
                            .foregroundStyle(.red)
                            .widgetAccentable()
                        if event.freeFood {
                            Image(systemName: "fork.knife").accessibilityLabel("Free Food")
                        }
                    }
                    .font(.caption.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    Text(event.story.title).font(.headline).lineLimit(family == .accessoryRectangular ? 2 : 3)
                    if let location = event.location, family != .accessoryRectangular {
                        Label(location, systemImage: "mappin").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                } else if entry.content == .freeFood {
                    Label("Free Food", systemImage: "fork.knife").font(.caption.bold()).foregroundStyle(.secondary)
                    Text("No upcoming events mention free food.").font(.subheadline)
                } else if let news = entry.news {
                    headline(news)
                } else {
                    Text("Terp Daily").font(.headline)
                    Text("No campus news right now.").font(.caption)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if family == .systemMedium, entry.event != nil, let news = entry.news, let url = news.url {
                Divider()
                Link(destination: url) {
                    VStack(alignment: .leading, spacing: 6) { headline(news) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .widgetURL(entry.event?.story.url ?? (entry.content == .freeFood ? nil : entry.news?.url))
        .containerBackground(.background, for: .widget)
    }

    /// Medium size has room for three.
    @ViewBuilder private var headlineList: some View {
        Label("Campus News", systemImage: "newspaper").font(.caption.bold()).foregroundStyle(.secondary)
        ForEach(entry.headlines, id: \.id) { news in
            if let url = news.url {
                Link(destination: url) {
                    Text(news.title).font(.subheadline.weight(.semibold)).lineLimit(entry.headlines.count > 2 ? 1 : 2)
                }
            }
        }
    }

    @ViewBuilder
    private func headline(_ news: CampusSnapshot.Story) -> some View {
        Label("Campus News", systemImage: "newspaper").font(.caption.bold()).foregroundStyle(.secondary)
        Text(news.title).font(.subheadline.weight(.semibold)).lineLimit(family == .accessoryRectangular ? 2 : 4)
    }
}

@main
struct CampusWidgets: WidgetBundle {
    var body: some Widget {
        CampusWidget()
        NextClassWidget()
        ClassLiveActivityWidget()
        CampusControl()
    }
}

struct CampusWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: CampusSnapshot.kind, intent: AgendaIntent.self, provider: AgendaProvider()) {
            CampusWidgetView(entry: $0)
        }
        .configurationDisplayName("Terp Daily")
        .description("See the next campus event, free food or the latest news.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
