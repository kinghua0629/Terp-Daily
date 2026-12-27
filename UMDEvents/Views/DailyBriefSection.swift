import SwiftUI

/// Below Today on the All tab. Every sentence opens the story it came from.
struct DailyBriefSection: View {
    @Environment(AppEnvironment.self) private var environment
    let brief: DailyBrief
    let articles: [String: Article]

    var body: some View {
        Section {
            ForEach(brief.points) { point in
                if let article = articles[point.articleID] {
                    NavigationLink(value: article.id) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(point.text).font(.subheadline)
                            Text(detail(article)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
        } header: {
            HStack {
                Label("Daily Brief", systemImage: "sparkles")
                Spacer()
                if environment.isWritingBrief {
                    ProgressView()
                } else if Summarizer.isAvailable {
                    Button("Rewrite", systemImage: "arrow.clockwise") { Task { await environment.updateBrief(force: true) } }
                        .labelStyle(.iconOnly)
                }
            }
        } footer: {
            Text("Written by Apple Intelligence on this iPhone. It can make mistakes, so open the story to check.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func detail(_ article: Article) -> String {
        article.eventStart == nil ? article.sourceName : article.eventDetails
    }
}
