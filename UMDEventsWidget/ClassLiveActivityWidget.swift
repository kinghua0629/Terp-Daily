import ActivityKit
import SwiftUI
import WidgetKit

struct ClassLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ClassActivityAttributes.self) { context in
            let now = Self.date(for: context)
            let state = context.state.shown(at: now)
            ClassLiveActivityBanner(state: state, now: now, isPromoted: state.isPromoted(from: context.state))
                .activityBackgroundTint(.black.opacity(0.85))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(context.state.buildingID.flatMap(ClassAgenda.url(buildingID:)))
        } dynamicIsland: { context in
            let now = Self.date(for: context)
            let state = context.state.shown(at: now)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading, priority: 1) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let title = state.title {
                            Label(title, systemImage: state.symbol)
                                .font(.headline)
                                .lineLimit(1)
                            if let place = state.place {
                                Text(place).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        } else {
                            Label("No more classes today", systemImage: "checkmark.circle")
                                .font(.headline)
                                .lineLimit(1)
                        }
                    }
                    // A long title, like an exam's, doesn't fit beside the camera.
                    .dynamicIsland(verticalPlacement: .belowIfTooWide)
                    .privacySensitive()
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let range = state.countdown(from: now) {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(state.currentEnd != nil ? "Remaining" : "Starts in")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            CountdownText(range: range, now: now).font(.headline.monospacedDigit())
                        }
                        // Clear of the rounded corner.
                        .padding([.top, .trailing], 4)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Group {
                        if state.currentTitle != nil {
                            HStack(spacing: 6) {
                                if let next = state.nextLine {
                                    Image(systemName: "arrow.right.circle.fill").foregroundStyle(.secondary)
                                    Text(next).font(.caption).lineLimit(1)
                                } else if !state.isPromoted(from: context.state) {
                                    Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
                                    Text("Last class today").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .privacySensitive()
                }
            } compactLeading: {
                HStack(spacing: 4) {
                    Image(systemName: state.symbol).foregroundStyle(.red)
                    Text(state.title ?? "")
                        .font(.caption2.bold())
                        .lineLimit(1)
                }
                .privacySensitive()
            } compactTrailing: {
                if let range = state.countdown(from: now) {
                    CountdownText(range: range, now: now)
                        .font(.caption2.monospacedDigit().bold())
                        .frame(maxWidth: 48)
                }
            } minimal: {
                Image(systemName: state.symbol).foregroundStyle(.red)
            }
            .widgetURL(context.state.buildingID.flatMap(ClassAgenda.url(buildingID:)))
        }
    }

    /// The system draws the activity again once it's stale, which is when a class ends or starts.
    private static func date(for context: ActivityViewContext<ClassActivityAttributes>) -> Date {
        guard context.isStale, let change = context.state.changesAt else { return .now }
        return max(.now, change)
    }
}

extension ClassActivityAttributes.ContentState {
    fileprivate var title: String? { currentTitle ?? nextTitle }

    fileprivate var place: String? {
        let place = currentTitle != nil ? currentPlace : nextPlace
        return place?.isEmpty == false ? place : nil
    }

    fileprivate var symbol: String {
        guard title != nil else { return "checkmark.circle" }
        return (currentTitle != nil ? currentIsExam : nextIsExam) ? "pencil.and.list.clipboard" : "backpack"
    }

    /// Stops at zero instead of counting up past the start.
    fileprivate func countdown(from now: Date) -> ClosedRange<Date>? {
        guard let target = currentEnd ?? nextStart else { return nil }
        return min(currentStart ?? now, target)...target
    }

    fileprivate var nextLine: String? {
        guard let nextTitle else { return nil }
        let parts = [nextTitle, nextPlace, nextStart.map(Self.time)].compactMap { $0 }.filter { !$0.isEmpty }
        return String(localized: "Next: \(parts.joined(separator: " · "))")
    }

    /// The next class has become the current one, so what follows it is unknown until the app runs again.
    fileprivate func isPromoted(from original: Self) -> Bool {
        currentTitle != nil && currentStart != original.currentStart
    }

    fileprivate static func time(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.hour().minute()
        style.timeZone = ClassAgenda.timeZone
        return date.formatted(style)
    }
}

/// A timer asks for all the width it can get, which would cut off the title beside it.
private struct CountdownText: View {
    let range: ClosedRange<Date>
    let now: Date

    /// The widest the text gets, since it only shrinks from here.
    private var widest: String {
        switch range.upperBound.timeIntervalSince(now) {
        case ..<3600: "00:00"
        case ..<36_000: "0:00:00"
        default: "00:00:00"
        }
    }

    var body: some View {
        Text(verbatim: widest)
            .hidden()
            .overlay(alignment: .trailing) {
                Text(timerInterval: range, countsDown: true)
                    .multilineTextAlignment(.trailing)
            }
            .foregroundStyle(.red)
    }
}

private struct ClassLiveActivityBanner: View {
    let state: ClassActivityAttributes.ContentState
    let now: Date
    let isPromoted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title = state.title {
                HStack(alignment: .firstTextBaseline) {
                    Label(title, systemImage: state.symbol)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer()
                    if let range = state.countdown(from: now) {
                        CountdownText(range: range, now: now).font(.title3.monospacedDigit().bold())
                    }
                }
                HStack(alignment: .firstTextBaseline) {
                    if let place = state.place {
                        Label(place, systemImage: "mappin.and.ellipse")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1)
                    }
                    Spacer()
                    if let end = state.currentEnd {
                        Text("Until \(ClassActivityAttributes.ContentState.time(end))")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                    } else if let start = state.nextStart {
                        Text("Starts at \(ClassActivityAttributes.ContentState.time(start))")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
            } else {
                Label("No more classes today", systemImage: state.symbol)
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            if state.currentTitle != nil {
                if let next = state.nextLine {
                    footer(Text(next), symbol: "arrow.right.circle.fill")
                } else if !isPromoted {
                    footer(Text("Last class today"), symbol: "checkmark.circle")
                }
            }
        }
        .padding()
        .privacySensitive()
    }

    @ViewBuilder
    private func footer(_ text: Text, symbol: String) -> some View {
        Divider().overlay(.white.opacity(0.2))
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(.white.opacity(0.7))
            text.font(.caption).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
            Spacer(minLength: 0)
        }
    }
}
