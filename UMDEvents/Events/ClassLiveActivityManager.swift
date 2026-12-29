import ActivityKit
import Foundation

/// Starts, updates and ends the class Live Activity when the student opts in or their schedule changes.
@MainActor
enum ClassLiveActivityManager {
    static var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    static var isRunning: Bool {
        !Activity<ClassActivityAttributes>.activities.isEmpty
    }

    /// Reconciles running Live Activities with the student's current opt-in state and today's classes.
    /// Set `allowStart` to true only while the app is in the foreground (iOS restricts background starts).
    static func sync(settings: AppSettings, allowStart: Bool, now: Date = .now) async {
        let agenda = WidgetPublisher.agenda(
            classes: settings.classes, corrections: settings.examCorrections, now: now)
        let plan = ClassActivityPlanner.plan(from: agenda, at: now)
        let activities = Activity<ClassActivityAttributes>.activities
        // The system ends an activity after 8 hours. It stays listed but no longer takes updates.
        let primary = activities.first { $0.activityState == .active || $0.activityState == .stale }

        // Clean up duplicates and activities the system has ended.
        for extra in activities where extra.id != primary?.id {
            await extra.end(nil, dismissalPolicy: .immediate)
        }

        let canStart = allowStart && areActivitiesEnabled
        let action = ClassActivityPlanner.reconcile(
            enabled: settings.liveActivitiesEnabled,
            plan: plan,
            activeState: primary?.content.state,
            canStart: canStart)

        switch action {
        case .start(let state, let staleDate):
            let termTitle = AcademicTerm.current(now: now).first?.title ?? "Terp Daily"
            let attributes = ClassActivityAttributes(termTitle: termTitle)
            let content = ActivityContent(state: state, staleDate: staleDate)
            _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
        case .update(let state, let staleDate):
            guard let primary else { return }
            let content = ActivityContent(state: state, staleDate: staleDate)
            await primary.update(content)
        case .end:
            for activity in activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        case .none:
            break
        }
    }

    static func endAll() async {
        for activity in Activity<ClassActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
