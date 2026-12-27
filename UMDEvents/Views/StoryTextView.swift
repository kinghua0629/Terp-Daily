import SwiftUI

/// The text of a story, below its summary.
struct StoryTextView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Full Story")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(StoryText.blocks(text).enumerated()), id: \.offset) { _, block in
                switch block.kind {
                case .paragraph:
                    Text(block.text)
                case .heading:
                    Text(block.text).font(.headline).padding(.top, 6).accessibilityAddTraits(.isHeader)
                case .bullet:
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: "\u{2022}").accessibilityHidden(true)
                        Text(block.text)
                    }
                }
            }
        }
        .lineSpacing(4)
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
