import AppIntents

/// The parts of the app that the Control Center button and the Shortcuts app can open.
enum CampusScreen: String, AppEnum {
    case events, news, search, map, deadlines

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Screen"
    static let caseDisplayRepresentations: [CampusScreen: DisplayRepresentation] = [
        .events: "Events", .news: "News", .search: "Search", .map: "Campus Map", .deadlines: "Registration Deadlines",
    ]

    var title: LocalizedStringResource {
        switch self {
        case .events: "Events"
        case .news: "News"
        case .search: "Search"
        case .map: "Campus Map"
        case .deadlines: "Registration Deadlines"
        }
    }

    var symbol: String {
        switch self {
        case .events: "calendar"
        case .news: "newspaper"
        case .search: "magnifyingglass"
        case .map: "map"
        case .deadlines: "calendar.badge.clock"
        }
    }

    /// Set by the app at launch. The widget extension only describes the button; opening always runs in the app.
    @MainActor static var open: (CampusScreen) -> Void = { _ in }
}

struct OpenScreenIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Screen"
    static let description = IntentDescription("Opens a part of UMD Events, such as the campus map.")
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "Screen", default: .events) var screen: CampusScreen

    static var parameterSummary: some ParameterSummary { Summary("Open \(\.$screen)") }

    init() {}
    init(screen: CampusScreen) { self.screen = screen }

    @MainActor func perform() async throws -> some IntentResult {
        CampusScreen.open(screen)
        return .result()
    }
}
