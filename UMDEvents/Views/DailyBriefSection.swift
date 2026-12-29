import SwiftUI

/// Below Today on the All tab. Combines weather, today's classes, saved events and campus headlines.
struct DailyBriefSection: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    let brief: MorningBrief
    let now: Date

    var body: some View {
        Section {
            if let weather = brief.weather {
                weatherRow(weather)
            }
            if !brief.classes.isEmpty {
                classesRow
            }
            ForEach(brief.savedEvents) { event in
                NavigationLink(value: event.id) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(settings.showsOriginalTitles ? event.title : event.listTitle)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(2)
                            Text(event.eventDetails)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    } icon: {
                        Image(systemName: "bookmark.fill").foregroundStyle(.purple)
                    }
                }
            }
            if brief.usesAI {
                ForEach(brief.aiPoints) { point in
                    if let article = brief.aiArticles[point.articleID] {
                        NavigationLink(value: article.id) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(point.text).font(.subheadline)
                                Text(detail(article)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                    }
                }
            } else {
                ForEach(brief.fallbackHeadlines) { article in
                    NavigationLink(value: article.id) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(settings.showsOriginalTitles ? article.title : article.listTitle)
                                .font(.subheadline)
                                .lineLimit(2)
                            Text(detail(article)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
        } header: {
            HStack {
                Label("Morning Brief", systemImage: brief.usesAI ? "sparkles" : "sun.horizon")
                Spacer()
                if environment.isWritingBrief {
                    ProgressView()
                } else {
                    Button("Refresh Brief", systemImage: "arrow.clockwise") {
                        Task { await environment.updateBrief(force: true) }
                    }
                    .labelStyle(.iconOnly)
                }
            }
        } footer: {
            Text(footerText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func weatherRow(_ weather: CampusWeather) -> some View {
        let current = weather.temperatureText(weather.currentCelsius)
        let high = weather.temperatureText(weather.highCelsius)
        let low = weather.temperatureText(weather.lowCelsius)
        return Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(current) · \(weather.condition)")
                    .font(.subheadline.weight(.semibold))
                if let precip = weather.precipitationChance, precip > 0 {
                    Text("College Park · H \(high) L \(low) · \(precip)% precip")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("College Park · H \(high) L \(low)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: weather.symbol)
                .symbolRenderingMode(.multicolor)
        }
    }

    @ViewBuilder
    private var classesRow: some View {
        let highlighted = brief.highlightedClass(at: now)
        let label = Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(classesTitle)
                    .font(.subheadline.weight(.semibold))
                if let highlighted {
                    Text(classDetail(highlighted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        } icon: {
            Image(systemName: highlighted?.isExam == true ? "pencil.and.list.clipboard" : "graduationcap.fill")
                .foregroundStyle(highlighted?.isExam == true ? .red : .blue)
        }
        if let buildingID = highlighted?.buildingID {
            NavigationLink(value: CampusMapRoute(buildingID: buildingID)) { label }
        } else {
            label
        }
    }

    private var classesTitle: String {
        let exams = brief.classes.filter(\.isExam).count
        let meetings = brief.classes.count - exams
        if exams > 0 && meetings == 0 {
            return exams == 1
                ? String(localized: "1 final exam today")
                : String(localized: "\(exams) final exams today")
        }
        return brief.classes.count == 1
            ? String(localized: "1 class today")
            : String(localized: "\(brief.classes.count) classes today")
    }

    private func classDetail(_ item: MorningBrief.ClassItem) -> String {
        let time = item.start.formatted(.dateTime.hour().minute().onCampus)
        let parts = [item.title, time, item.place].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.joined(separator: " · ")
    }

    private var footerText: LocalizedStringKey {
        switch (brief.usesAI, brief.weather != nil) {
        case (true, true):
            "Written by Apple Intelligence on this iPhone. Open a story to check. Weather from Open-Meteo."
        case (true, false):
            "Written by Apple Intelligence on this iPhone. It can make mistakes, so open the story to check."
        case (false, true):
            "Built on this iPhone from your schedule, bookmarks and downloaded stories. Weather from Open-Meteo."
        case (false, false):
            "Built on this iPhone from your schedule, bookmarks and downloaded stories."
        }
    }

    private func detail(_ article: Article) -> String {
        article.eventStart == nil ? article.sourceName : article.eventDetails
    }
}
