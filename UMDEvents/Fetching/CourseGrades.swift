import Foundation

/// A course's average GPA from PlanetTerp, a student-run site. Only the course code is sent.
enum CourseGrades {
    /// Nil when PlanetTerp has no grades for the course or can't be reached: it's a nice extra, not worth an error.
    static func average(_ course: String) async -> Double? {
        var url = URLComponents(string: "https://planetterp.com/api/v1/course")!
        url.queryItems = [URLQueryItem(name: "name", value: course)]
        guard let data = try? await FeedFetcher.download(url.url!, timeout: 10) else { return nil }
        return parse(data)
    }

    static func parse(_ data: Data) -> Double? {
        struct Wire: Decodable { var average_gpa: Double? }
        guard let gpa = (try? JSONDecoder().decode(Wire.self, from: data))?.average_gpa, gpa > 0, gpa <= 4 else { return nil }
        return gpa
    }

    static func page(_ course: String) -> URL { URL(string: "https://planetterp.com/course/")!.appending(path: course) }
}
