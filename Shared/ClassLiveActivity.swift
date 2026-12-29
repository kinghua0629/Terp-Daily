import ActivityKit
import Foundation

/// Live Activity data for the current class/exam and next classroom on the Lock Screen and Dynamic Island.
struct ClassActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var currentTitle: String?
        var currentPlace: String?
        var currentStart: Date?
        var currentEnd: Date?
        var currentIsExam: Bool

        var nextTitle: String?
        var nextPlace: String?
        var nextStart: Date?
        var nextEnd: Date?
        var nextIsExam: Bool

        /// Building ID to open on Campus Map when tapped (prefers next classroom).
        var buildingID: String?
        /// Campus day ("yyyy-MM-dd") this activity covers.
        var day: String

        /// When this stops being right: the current class ends or the next one starts.
        var changesAt: Date? { currentEnd ?? nextStart }

        /// What to show at `date`. The app usually isn't running when a class ends, so the widget moves on by itself.
        func shown(at date: Date) -> ContentState {
            var state = self
            if let end = state.currentEnd, end <= date {
                state.currentTitle = nil
                state.currentPlace = nil
                state.currentStart = nil
                state.currentEnd = nil
                state.currentIsExam = false
            }
            guard state.currentTitle == nil, let start = state.nextStart, start <= date else { return state }
            if let end = state.nextEnd, end > date {
                state.currentTitle = state.nextTitle
                state.currentPlace = state.nextPlace
                state.currentStart = start
                state.currentEnd = end
                state.currentIsExam = state.nextIsExam
            }
            state.nextTitle = nil
            state.nextPlace = nil
            state.nextStart = nil
            state.nextEnd = nil
            state.nextIsExam = false
            return state
        }
    }

    var termTitle: String
}

/// Pure planning and lifecycle reconciliation for class Live Activities.
enum ClassActivityPlanner {
    struct Plan: Equatable, Sendable {
        let state: ClassActivityAttributes.ContentState
        let staleDate: Date?
    }

    enum Action: Equatable, Sendable {
        case start(ClassActivityAttributes.ContentState, Date?)
        case update(ClassActivityAttributes.ContentState, Date?)
        case end
        case none
    }

    /// Computes today's active or upcoming class state. Returns nil when today's schedule has ended.
    static func plan(from agenda: ClassAgenda, at now: Date = .now) -> Plan? {
        let calendar = ClassAgenda.calendar
        let today = agenda.items.filter { item in
            guard item.end > now else { return false }
            return item.start <= now || calendar.isDate(item.start, inSameDayAs: now)
        }
        let current = today.first { $0.start <= now && $0.end > now }
        let next = today.first { $0.start > now }
        guard current != nil || next != nil else { return nil }

        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let state = ClassActivityAttributes.ContentState(
            currentTitle: current?.title,
            currentPlace: current?.place,
            currentStart: current?.start,
            currentEnd: current?.end,
            currentIsExam: current?.isExam ?? false,
            nextTitle: next?.title,
            nextPlace: next?.place,
            nextStart: next?.start,
            nextEnd: next?.end,
            nextIsExam: next?.isExam ?? false,
            buildingID: next?.buildingID ?? current?.buildingID,
            day: day)
        return Plan(state: state, staleDate: state.changesAt)
    }

    static func reconcile(
        enabled: Bool,
        plan: Plan?,
        activeState: ClassActivityAttributes.ContentState?,
        canStart: Bool
    ) -> Action {
        guard enabled, let plan else {
            return activeState != nil ? .end : .none
        }
        if let activeState {
            return activeState == plan.state ? .none : .update(plan.state, plan.staleDate)
        }
        return canStart ? .start(plan.state, plan.staleDate) : .none
    }
}
