import Foundation
import SwiftData
import WidgetKit

@MainActor
enum WidgetPublisher {
    static func publish(container: ModelContainer, sources: [FeedSource], now: Date = .now) {
        guard let file = CampusSnapshot.file else { return }
        guard let snapshot = try? snapshot(container: container, sources: sources, now: now) else { return }
        if let data = try? Data(contentsOf: file),
            (try? JSONDecoder().decode(CampusSnapshot.self, from: data)) == snapshot
        {
            return
        }
        do {
            try JSONEncoder().encode(snapshot).write(to: file, options: .atomic)
            WidgetCenter.shared.reloadTimelines(ofKind: CampusSnapshot.kind)
        } catch {
            print("Could not update widget snapshot: \(error)")
        }
    }

    /// Classes and exams for the Next Class widget. The file goes away with the last class.
    static func publishClasses(settings: AppSettings, now: Date = .now) {
        guard let file = ClassAgenda.file else { return }
        let stored = try? Data(contentsOf: file)
        do {
            if settings.classes.isEmpty {
                guard stored != nil else { return }
                try FileManager.default.removeItem(at: file)
            } else {
                let agenda = agenda(classes: settings.classes, corrections: settings.examCorrections, now: now)
                guard stored.flatMap({ try? JSONDecoder().decode(ClassAgenda.self, from: $0) }) != agenda else { return }
                try JSONEncoder().encode(agenda).write(to: file, options: .atomic)
            }
            WidgetCenter.shared.reloadTimelines(ofKind: ClassAgenda.kind)
        } catch {
            print("Could not update class widget: \(error)")
        }
    }

    static func agenda(classes: [ClassSection], corrections: [String: ExamCorrection], now: Date) -> ClassAgenda {
        // Long enough to reach the next term from a break.
        let window = now..<now.addingTimeInterval(120 * 86_400)
        let meetings = Schedule.classBlocks(classes, in: window).filter { $0.end > now }.map {
            ClassAgenda.Item(
                title: $0.title, start: $0.start, end: $0.end, place: $0.place.flatMap { $0.isEmpty ? nil : $0 },
                buildingID: $0.place.flatMap(CampusBuilding.classroom)?.id)
        }
        let exams = FinalExam.all(for: classes, corrections: corrections).filter { $0.end > now }.map {
            ClassAgenda.Item(
                title: $0.title, start: $0.start, end: $0.end, place: $0.place,
                buildingID: $0.place.flatMap(CampusBuilding.classroom)?.id, isExam: true)
        }
        return ClassAgenda(items: Array((meetings + exams).sorted { ($0.start, $0.title) < ($1.start, $1.title) }.prefix(400)))
    }

    static func snapshot(container: ModelContainer, sources: [FeedSource], now: Date) throws -> CampusSnapshot {
        let enabled = Set(sources.filter { !$0.isCustom }.map(\.id))
        // Use a fresh context after the background writer commits. Only public feed data crosses the app boundary.
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<Article>(sortBy: [SortDescriptor(\.published, order: .reverse)])
        let articles = try context.fetch(descriptor)
        let visible = articles.filter { enabled.contains($0.sourceID) && !$0.isAwayGame }
        let events = visible.compactMap { article -> CampusSnapshot.Event? in
            guard !article.isCancelled, let start = article.eventStart, start > now else { return nil }
            return .init(
                story: .init(id: article.id, title: article.listTitle), start: start,
                location: article.location, freeFood: article.hasFreeFood,
                allDay: article.isAllDay ? true : nil)
        }.sorted { ($0.start, $0.story.id) < ($1.start, $1.story.id) }.prefix(150)  // one timeline entry each
        let news = visible.lazy.filter { $0.category == .news }.prefix(3)
            .map { CampusSnapshot.Story(id: $0.id, title: $0.listTitle) }
        return CampusSnapshot(events: Array(events), news: news.first, moreNews: Array(news.dropFirst()))
    }
}
