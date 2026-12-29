import SafariServices
import SwiftData
import SwiftUI
import Translation

struct ArticleDetailView: View {
    @Environment(AppEnvironment.self) private var environment
    @Query private var results: [Article]
    @State private var isSummarizing = false
    @State private var isLoadingText = false
    @State private var showSafari = false
    @State private var canTranslate = false
    @State private var showTranslation = true
    @State private var isTranslating = false
    @State private var translationFailed = false
    @State private var translationConfig: TranslationSession.Configuration?

    init(articleID: String) {
        _results = Query(filter: #Predicate<Article> { $0.id == articleID })
    }

    var body: some View {
        if let article = results.first {
            content(article)
        } else {
            ContentUnavailableView("Story Not Found", systemImage: "doc.questionmark")
        }
    }

    private func content(_ article: Article) -> some View {
        let translated = article.hasTranslation(for: TranslationSupport.targetKey) && showTranslation
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let url = article.imageURL {
                    StoryImage(url: url, style: .full)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(article.sourceName.uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tint)
                    Text(translated ? article.translatedTitle ?? article.title : article.title)
                        .font(.title2.bold())
                    if canTranslate {
                        TranslateButton(article: article, showTranslation: $showTranslation,
                                        isTranslating: isTranslating, failed: translationFailed) {
                            startTranslation()
                        }
                    }
                    if article.category != .events, !article.dateIsEstimated {
                        Text(article.published, format: .dateTime.year().month().day().hour().minute())
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if let start = article.eventStart {
                    EventInfo(article: article, start: start)
                    if article.isCancelled {
                        Label("Event Cancelled", systemImage: "calendar.badge.minus").foregroundStyle(.red)
                    } else if EventPlanning.end(start: start, end: article.eventEnd) > .now {
                        EventActions(article: article, start: start)
                    }
                }

                let fullText = article.fullText
                // Without a summary of its own, the card would only repeat how the story starts.
                if fullText == nil || article.hasAISummary || isSummarizing || !article.rawSummary.isEmpty {
                    SummaryCard(article: article, isSummarizing: isSummarizing, showTranslation: translated,
                                isShortened: fullText != nil)
                }

                if article.isSafetyAlert {
                    Text("This app checks for alerts only when it refreshes. For emergencies, rely on official UMD Alerts messages.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let url = article.link {
                    Group {
                        if fullText != nil {
                            linkButton("Open Original Page").buttonStyle(.bordered)
                        } else {
                            linkButton(article.eventStart == nil ? "Read Full Article" : "View Event")
                                .buttonStyle(.borderedProminent)
                        }
                    }
                    .controlSize(.large)
                    .sheet(isPresented: $showSafari) {
                        SafariView(url: url).ignoresSafeArea()
                    }
                }

                if let fullText {
                    StoryTextView(text: translated ? article.translatedContent ?? fullText : fullText)
                } else if isLoadingText {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Loading the full story…").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(article.isSaved ? "Remove Bookmark" : "Save", systemImage: article.isSaved ? "bookmark.fill" : "bookmark") {
                    environment.toggleSaved(article)
                }
            }
            if let url = article.link {
                ToolbarItem(placement: .topBarTrailing) { ShareLink(item: url) }
            }
        }
        .translationTask(translationConfig) { session in
            await translate(article, using: session)
        }
        .task(id: article.id) {
            article.isRead = true
            canTranslate = await TranslationSupport.isOffered()
            isLoadingText = true
            await environment.loadFullText(article)
            isLoadingText = false
            guard !article.hasAISummary, !article.isSafetyAlert, article.summaryAttempts < 2, Summarizer.isAvailable else { return }
            isSummarizing = true
            await environment.summarize(article)
            isSummarizing = false
        }
    }

    private func linkButton(_ title: LocalizedStringKey) -> some View {
        Button { showSafari = true } label: {
            Label(title, systemImage: "safari").frame(maxWidth: .infinity)
        }
    }

    private func startTranslation() {
        translationFailed = false
        isTranslating = true
        if translationConfig == nil {
            translationConfig = TranslationSupport.configuration()
        } else {
            translationConfig?.invalidate()   // re-runs .translationTask
        }
    }

    /// Translates whatever isn't translated yet: title, original summary and full story. The first time,
    /// the system may ask the user to download the language; everything then runs on device.
    private func translate(_ article: Article, using session: TranslationSession) async {
        defer { isTranslating = false }
        let language = TranslationSupport.targetKey
        let source = article.content
        do {
            let translations = try await session.translate(article.untranslated(for: language))
            article.apply(translations: translations, of: source, language: language)
            showTranslation = true
        } catch {
            if Task.isCancelled { return }
            translationFailed = true
        }
        // Left set, it would run again each time this screen reappears.
        translationConfig = nil
    }
}

private struct TranslateButton: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let article: Article
    @Binding var showTranslation: Bool
    let isTranslating: Bool
    let failed: Bool
    let translate: () -> Void

    var body: some View {
        let layout = typeSize >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            if isTranslating {
                ProgressView().controlSize(.small)
                Text("Translating…").foregroundStyle(.secondary)
            } else {
                let language = TranslationSupport.targetKey
                // The list may have translated the title alone.
                if !article.untranslated(for: language).isEmpty {
                    Button("Translate", systemImage: "translate", action: translate)
                }
                if article.hasTranslation(for: language) {
                    Button(showTranslation ? "Show Original" : "Show Translation", systemImage: "translate") {
                        showTranslation.toggle()
                    }
                }
            }
            if failed {
                Text("Translation failed. Try again later.").foregroundStyle(.red)
            }
        }
        .font(.subheadline)
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
    }
}

private struct EventInfo: View {
    let article: Article
    let start: Date

    private var time: String {
        guard let end = article.eventEnd else { return start.formatted(article.eventTimeFormat) }
        var interval = Date.IntervalFormatStyle.interval.weekday().month().day()
        interval.timeZone = ICalParser.defaultTimeZone
        if article.isAllDay {
            // More than one day; the end is midnight after the last one.
            guard end.timeIntervalSince(start) > 90_000 else { return start.formatted(article.eventTimeFormat) }
            return (start..<end.addingTimeInterval(-1)).formatted(interval)
        }
        return (start..<max(end, start)).formatted(interval.hour().minute())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(time, systemImage: "calendar")
            if !article.isAllDay && TimeZone.current != ICalParser.defaultTimeZone {
                Text("Maryland time").font(.caption).foregroundStyle(.secondary)
            }
            if let location = article.location {
                if !article.isAwayGame, let building = CampusBuilding.matching(location: location) {
                    NavigationLink(value: CampusMapRoute(buildingID: building.id)) {
                        Label(location, systemImage: "map")
                    }
                } else if let url = EventPlanning.mapURL(location: location, onCampus: !article.isAwayGame) {
                    Link(destination: url) { Label(location, systemImage: "map") }
                } else {
                    Label(location, systemImage: "mappin.and.ellipse")
                }
            }
        }
        .font(.subheadline)
    }
}

private struct SummaryCard: View {
    let article: Article
    let isSummarizing: Bool
    var showTranslation = false
    /// The full story follows, so a long original summary needn't be shown whole.
    var isShortened = false

    private var originalSummary: String {
        if showTranslation, let translated = article.translatedSummary { return translated }
        return article.fallbackSummary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if article.hasAISummary {
                Label("Apple Intelligence Summary", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.purple)
            } else {
                Label("Original Summary", systemImage: "text.alignleft")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if isSummarizing {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Summarizing on device…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if let headline = article.aiHeadline {
                Text(headline).font(.headline)
            }

            if let summary = article.aiSummary {
                Text(summary)
            } else if !originalSummary.isEmpty {
                Text(originalSummary).lineLimit(isShortened ? 6 : nil)
            } else if !isSummarizing {
                Text("No summary available.").foregroundStyle(.secondary)
            }

            if !article.aiKeyPoints.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(article.aiKeyPoints, id: \.self) { point in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "circle.fill").font(.system(size: 5))
                            Text(point)
                        }
                    }
                }
                .font(.subheadline)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .animation(.default, value: article.hasAISummary)
    }
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
