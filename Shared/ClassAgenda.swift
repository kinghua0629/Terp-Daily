import Foundation

/// The coming classes and final exams, for the Next Class widget. Kept apart from `CampusSnapshot`, which only holds
/// public events, and deleted when the user has no classes.
struct ClassAgenda: Codable, Equatable {
    static let kind = "NextClass"
    static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: CampusSnapshot.group)?
            .appendingPathComponent("class-agenda.json")
    }

    struct Item: Codable, Hashable {
        let title: String
        let start: Date
        let end: Date
        var place: String?
        /// For opening the campus map.
        var buildingID: String?
        var isExam = false

        var url: URL? { buildingID.flatMap(ClassAgenda.url(buildingID:)) }
    }

    let items: [Item]

    static let timeZone = TimeZone(identifier: "America/New_York") ?? .current
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// What's in progress, then what comes next.
    func coming(at date: Date, limit: Int = 3) -> [Item] { Array(items.lazy.filter { $0.end > date }.prefix(limit)) }

    /// When the widget has something else to show: a class starts or ends, or "Monday" becomes today.
    func changes(from now: Date, limit: Int = 60) -> [Date] {
        let moments = items.flatMap { [Self.calendar.startOfDay(for: $0.start), $0.start, $0.end] }
        return [now] + Set(moments.filter { $0 > now }).sorted().prefix(limit)
    }

    static func url(buildingID: String) -> URL? {
        var parts = URLComponents()
        parts.scheme = "umdevents"
        parts.host = "building"
        parts.queryItems = [URLQueryItem(name: "id", value: buildingID)]
        return parts.url
    }

    static func buildingID(from url: URL) -> String? {
        guard url.scheme == "umdevents", url.host == "building" else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value
    }
}
