import SwiftUI
import Translation

/// A toolbar menu that translates every title in a list at once.
struct TitleTranslation: ViewModifier {
    /// The titles go through in batches, nearest the top first, so the list fills in as it works.
    private static let batchSize = 40

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    let articles: [Article]
    @State private var canTranslate = false
    @State private var isTranslating = false
    @State private var failed = false
    @State private var configuration: TranslationSession.Configuration?

    private var untranslated: [Article] {
        let language = TranslationSupport.targetKey
        return articles.filter { !$0.hasTranslation(for: language) }
    }

    func body(content: Content) -> some View {
        content
            .toolbar {
                if canTranslate {
                    ToolbarItem(placement: .topBarTrailing) { menu }
                }
            }
            .translationTask(configuration) { await translate(using: $0) }
            .task { canTranslate = await TranslationSupport.isOffered() }
            .alert("Translation failed. Try again later.", isPresented: $failed) {}
    }

    @ViewBuilder private var menu: some View {
        if isTranslating {
            ProgressView().accessibilityLabel("Translating…")
        } else {
            Menu("Translate", systemImage: "translate") {
                let count = untranslated.count
                Button("Translate Titles", systemImage: "translate") { start() }
                    .disabled(count == 0)
                if count < articles.count {
                    @Bindable var settings = settings
                    Toggle("Show Original Titles", systemImage: "doc.plaintext", isOn: $settings.showsOriginalTitles)
                }
            }
            .onChange(of: settings.showsOriginalTitles) { publishWidget() }
        }
    }

    private func start() {
        settings.showsOriginalTitles = false
        isTranslating = true
        if configuration == nil {
            configuration = TranslationSupport.configuration()
        } else {
            configuration?.invalidate()
        }
    }

    /// Opening a story in the middle cancels this. It carries on when the list is back on screen.
    private func translate(using session: TranslationSession) async {
        isTranslating = true
        defer { isTranslating = false }
        let language = TranslationSupport.targetKey
        var rest = untranslated[...]
        do {
            while !rest.isEmpty {
                let batch = rest.prefix(Self.batchSize)
                rest = rest.dropFirst(Self.batchSize)
                let titles = try await session.translate(batch.map { ($0.id, $0.title) })
                // A refresh may have removed a story in the meantime.
                for article in batch where article.modelContext != nil && !article.isDeleted {
                    if let title = titles[article.id] { article.apply(translatedTitle: title, language: language) }
                }
                try? environment.container.mainContext.save()
            }
        } catch {
            if Task.isCancelled { return }
            // Closing the system's language download sheet isn't a failure.
            failed = (error as? CocoaError)?.code != .userCancelled
        }
        // Left set, it would run again each time the list appears.
        configuration = nil
        publishWidget()
    }

    private func publishWidget() {
        WidgetPublisher.publish(container: environment.container, sources: settings.enabledSources)
    }
}
