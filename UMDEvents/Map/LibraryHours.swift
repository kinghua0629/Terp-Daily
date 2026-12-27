import Foundation

/// Today's opening hours of the campus libraries, from the list in the menu of lib.umd.edu.
struct LibraryHours: Equatable, Sendable {
    struct Entry: Equatable, Identifiable, Sendable {
        let library: String
        /// As the library writes it, like "8am – 11pm" or "Closed".
        let hours: String

        var id: String { library }
    }

    /// "yyyy-MM-dd"
    let day: String
    let entries: [Entry]

    static let page = URL(string: "https://umd.libcal.com/hours")!
    private static let source = URL(string: "https://www.lib.umd.edu/visit")!

    /// Which building each library is in, by the building's code. The name is matched from its start.
    private static let buildings = [
        "McKeldin": "MCK", "Hornbake": "HBK", "Special Collections in Hornbake": "HBK", "Architecture": "ARC",
        "Art": "ASY", "Michelle Smith Performing Arts": "PAC", "STEM": "MTH",
    ]

    static func hasLibrary(_ building: CampusBuilding) -> Bool { buildings.values.contains(building.code) }

    func entries(in building: CampusBuilding) -> [Entry] { entries.filter { Self.buildings[$0.library] == building.code } }

    @MainActor private static var cached: (hours: LibraryHours, loaded: Date)?

    /// Nil when the page can't be read or shows another day.
    @MainActor static func today(now: Date = .now) async -> LibraryHours? {
        let day = AcademicTerm.day(now)
        if let cached, cached.hours.day == day, now.timeIntervalSince(cached.loaded) < 3600 { return cached.hours }
        guard let data = try? await FeedFetcher.download(source),
            let hours = parse(String(decoding: data, as: UTF8.self)), hours.day == day else { return nil }
        cached = (hours, now)
        return hours
    }

    static func parse(_ html: String) -> LibraryHours? {
        let section = HTMLText.regex(#"aria-label="Library hours for ([^"]+)".*?</section>"#)
        guard let match = HTMLText.matches(section, in: html).first, let html = HTMLText.group(match, 0, in: html),
            let day = HTMLText.matches(section, in: html).first.flatMap({ HTMLText.group($0, 1, in: html) }).flatMap(CampusDay.long)
        else { return nil }
        // "McKeldin (MAIN)*" comes with a note for screen readers.
        let row = HTMLText.regex(#"<dt\b[^>]*>(.*?)</dt>\s*<dd\b[^>]*>(.*?)</dd>"#)
        let entries = HTMLText.matches(row, in: html).compactMap { match -> Entry? in
            guard let name = HTMLText.group(match, 1, in: html).map(line), let hours = HTMLText.group(match, 2, in: html).map(line)
            else { return nil }
            let library = name.prefix { $0 != "(" && $0 != "*" }.trimmingCharacters(in: .whitespaces)
            return buildings[library] == nil || hours.isEmpty || hours.count > 60 ? nil : Entry(library: library, hours: hours)
        }
        return entries.isEmpty ? nil : LibraryHours(day: day, entries: entries)
    }

    private static func line(_ html: String) -> String {
        HTMLText.plain(html).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
