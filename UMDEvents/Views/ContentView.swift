import CoreSpotlight
import EventKit
import SwiftData
import SwiftUI

enum AppTab: Hashable {
    case all
    case search
    case category(FeedCategory)
    case more

    /// iPhone fits five tabs. A sixth makes the system wrap the extra ones in its own navigation
    /// controller, which adds a second navigation bar, so these live in our own More tab.
    static let moreCategories: [FeedCategory] = [.sports, .department]

    static func containing(_ category: FeedCategory) -> AppTab {
        moreCategories.contains(category) ? .more : .category(category)
    }
}

enum PlanningScreen: Hashable { case week, classes, progress, gpa }

struct ContentView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @State private var calendar = CalendarAccess()
    @State private var selection: AppTab = .all
    /// Each tab keeps its own navigation stack.
    @State private var paths: [AppTab: NavigationPath] = [:]
    @State private var showSettings = false

    var body: some View {
        TabView(selection: $selection) {
            Tab("All", systemImage: "square.stack", value: AppTab.all) {
                feed(.all)
            }
            Tab(value: AppTab.category(.news)) {
                feed(.category(.news))
            } label: {
                Label { Text(FeedCategory.news.title) } icon: { Image(systemName: FeedCategory.news.symbol) }
            }
            // Use a regular tab: the search role pins its placement to the system's trailing position.
            Tab("Search", systemImage: "magnifyingglass", value: AppTab.search) {
                feed(.search)
            }
            Tab(value: AppTab.category(.events)) {
                feed(.category(.events))
            } label: {
                Label { Text(FeedCategory.events.title) } icon: { Image(systemName: FeedCategory.events.symbol) }
            }
            Tab("More", systemImage: "ellipsis", value: AppTab.more) {
                more
            }
        }
        .environment(calendar)
        .onOpenURL { url in
            if let id = CampusSnapshot.articleID(from: url) { environment.pendingArticleID = id }
            if let id = ClassAgenda.buildingID(from: url) { environment.pendingBuildingID = id }
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            environment.pendingArticleID = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String
        }
        .onChange(of: settings.disabledSourceIDs) { _, _ in
            WidgetPublisher.publish(container: environment.container, sources: settings.enabledSources)
            Task { await SpotlightIndex.update(container: environment.container, sources: settings.enabledSources) }
        }
        .onChange(of: settings.classes) { _, _ in calendar.reload() }
        .onChange(of: settings.examCorrections) { _, _ in calendar.reload() }
        .onChange(of: environment.registrarDates) { _, _ in calendar.reload() }
        .alert("Calendar Access", isPresented: $calendar.showPermissionHelp) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow full calendar access to check for conflicts on this iPhone. You can still add events without it.")
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            if calendar.schedule != nil { calendar.reload() }
        }
        .fullScreenCover(isPresented: Binding(
            get: { !settings.hasCompletedWelcome },
            set: { _ in }
        )) { WelcomeView() }
        .sheet(isPresented: $showSettings) { SettingsView().environment(calendar) }
        .task {
            calendar.reload()
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            let skipPrompt = arguments.contains("-skipNotificationPrompt")
            // `-openArticle <id>` opens a story on launch (for screenshots/manual testing).
            if let i = arguments.firstIndex(of: "-openArticle"), i + 1 < arguments.count {
                environment.pendingArticleID = arguments[i + 1]
            }
            // `-sampleBrief` fills the Daily Brief with plain titles: the simulator has no model to write one.
            if arguments.contains("-sampleBrief") {
                let stored = (try? environment.container.mainContext.fetch(FetchDescriptor<Article>())) ?? []
                let points = DailyBrief.items(from: stored).prefix(4).compactMap { item in
                    stored.first { $0.id == item.articleID }.map { DailyBrief.Point(articleID: $0.id, text: $0.title) }
                }
                settings.dailyBrief = DailyBrief(day: AcademicTerm.day(.now), language: "en", points: Array(points))
            }
            #else
            let skipPrompt = false
            #endif
            if !skipPrompt && settings.hasCompletedWelcome { await Notifier.requestAuthorization() }
            if environment.isStale { await environment.refresh(summarizeLimit: 10) }
        }
        .onChange(of: settings.hasCompletedWelcome) { _, completed in
            guard completed else { return }
            Task {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-skipNotificationPrompt") { return }
                #endif
                await Notifier.requestAuthorization()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            calendar.reload()
            Task { await ClassLiveActivityManager.sync(settings: settings, allowStart: true) }
            guard environment.isStale else { return }
            Task { await environment.refresh(summarizeLimit: 10) }
        }
        .onChange(of: environment.pendingArticleID, initial: true) { _, id in
            guard let id else { return }
            openFromNotification(id)
            environment.pendingArticleID = nil
        }
        .onChange(of: environment.pendingBuildingID, initial: true) { _, id in
            guard let id else { return }
            openInMore(CampusMapRoute(buildingID: id))
            environment.pendingBuildingID = nil
        }
        .onChange(of: environment.pendingDeadlines, initial: true) { _, pending in
            guard pending else { return }
            openInMore(RegistrationDeadlinesRoute())
            environment.pendingDeadlines = false
        }
        .onChange(of: environment.pendingScreen, initial: true) { _, screen in
            guard let screen else { return }
            open(screen)
            environment.pendingScreen = nil
        }
    }

    private func open(_ screen: CampusScreen) {
        switch screen {
        case .map: return openInMore(CampusMapRoute())
        case .deadlines: return openInMore(RegistrationDeadlinesRoute())
        case .events: selection = .category(.events)
        case .news: selection = .category(.news)
        case .search: selection = .search
        }
        showSettings = false
        paths[selection] = NavigationPath()
    }

    private func openInMore(_ route: some Hashable) {
        showSettings = false
        var path = NavigationPath()
        path.append(route)
        selection = .more
        paths[.more] = path
    }

    private func feed(_ tab: AppTab) -> some View {
        NavigationStack(path: pathBinding(tab)) {
            list(tab)
                .navigationDestination(for: String.self) { id in
                    ArticleDetailView(articleID: id)
                }
                .navigationDestination(for: CampusMapRoute.self) { CampusMapView(route: $0).id($0) }
        }
    }

    private var more: some View {
        NavigationStack(path: pathBinding(.more)) {
            List {
                Section("Academic Planning") {
                    NavigationLink(value: PlanningScreen.week) { Label("Weekly Schedule", systemImage: "calendar") }
                    NavigationLink(value: PlanningScreen.classes) { Label("Class Schedule", systemImage: "graduationcap") }
                    NavigationLink(value: PlanningScreen.gpa) { Label("GPA Calculator", systemImage: "function") }
                    NavigationLink(value: PlanningScreen.progress) { Label("Term Progress", systemImage: "chart.bar") }
                }
                ForEach(AppTab.moreCategories) { category in
                    NavigationLink(value: category) {
                        Label { Text(category.title) } icon: { Image(systemName: category.symbol) }
                    }
                }
                NavigationLink(value: CampusMapRoute()) { Label("Campus Map", systemImage: "map") }
                NavigationLink(value: RegistrationDeadlinesRoute()) {
                    Label("Registration Deadlines", systemImage: "calendar.badge.clock")
                }
            }
            .navigationTitle("More")
            .toolbar { settingsButton }
            .navigationDestination(for: PlanningScreen.self) { screen in
                switch screen {
                case .week: WeeklyScheduleView()
                case .classes: ClassScheduleView()
                case .progress: TermProgressView()
                case .gpa: GPACalculatorView()
                }
            }
            .navigationDestination(for: FeedCategory.self) { list(.category($0)) }
            .navigationDestination(for: RegistrationDeadlinesRoute.self) { _ in RegistrationDeadlinesView() }
            .navigationDestination(for: CampusMapRoute.self) { CampusMapView(route: $0).id($0) }
            .navigationDestination(for: String.self) { id in
                ArticleDetailView(articleID: id)
            }
        }
    }

    private func list(_ tab: AppTab) -> some View {
        FeedListView(category: category(of: tab), globalSearch: tab == .search)
            .navigationTitle(title(of: tab))
            .toolbar { settingsButton }
            .refreshable { await environment.refresh(summarizeLimit: 10) }
    }

    private var settingsButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Settings", systemImage: "gearshape") { showSettings = true }
        }
    }

    private func category(of tab: AppTab) -> FeedCategory? {
        if case .category(let category) = tab { return category }
        return nil
    }

    private func title(of tab: AppTab) -> Text {
        switch tab {
        case .all: Text("Terp Daily")
        case .search: Text("Search")
        case .more: Text("More")
        case .category(let category): Text(category.title)
        }
    }

    private func pathBinding(_ tab: AppTab) -> Binding<NavigationPath> {
        Binding { paths[tab] ?? NavigationPath() } set: { paths[tab] = $0 }
    }

    /// Opens the article in its category's tab (article IDs are "sourceID|guid").
    private func openFromNotification(_ id: String) {
        let sourceID = String(id.prefix { $0 != "|" })
        let category = settings.allSources.first { $0.id == sourceID }?.category
        let tab = category.map(AppTab.containing) ?? .all
        var path = NavigationPath()
        if tab == .more, let category { path.append(category) }
        path.append(id)
        selection = tab
        paths[tab] = path
    }
}
