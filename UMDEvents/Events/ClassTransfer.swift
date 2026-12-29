import CoreLocation
import Foundation
import MapKit

/// Estimated campus walking route between two known buildings.
struct WalkRoute: Codable, Equatable, Sendable {
    let travelTime: TimeInterval
    let distanceMeters: Double
    let isSameBuilding: Bool

    /// Rounded up so short walks never display as 0 min when changing buildings.
    var minutes: Int {
        isSameBuilding ? 0 : max(1, Int(ceil(travelTime / 60)))
    }
}

/// Transfer between two consecutive campus classes or exams on the same day.
struct ClassTransfer: Identifiable, Equatable, Sendable {
    /// Gap below which a transfer without route data is still flagged as tight.
    static let fallbackTightGap: TimeInterval = 900
    /// Minimum spare buffer after walking before flagging a transfer as tight.
    static let comfortBuffer: TimeInterval = 180
    /// Maximum gap between consecutive classes shown in daily transfer hints.
    static let defaultMaxGap: TimeInterval = 3600

    enum Tightness: Equatable, Sendable {
        case comfortable
        case tight
        case insufficient
    }

    let fromTitle: String
    let toTitle: String
    let fromPlace: String?
    let toPlace: String?
    let fromEnd: Date
    let toStart: Date
    let fromBuilding: CampusBuilding?
    let toBuilding: CampusBuilding?
    var route: WalkRoute?

    var id: String {
        "\(fromTitle)|\(toTitle)|\(Int(fromEnd.timeIntervalSince1970))|\(Int(toStart.timeIntervalSince1970))"
    }

    var gap: TimeInterval { toStart.timeIntervalSince(fromEnd) }
    var gapMinutes: Int { max(0, Int(gap / 60)) }
    var walkMinutes: Int? { route?.minutes }

    var hasKnownBuildings: Bool { fromBuilding != nil && toBuilding != nil }

    var tightness: Tightness {
        if let route {
            if route.isSameBuilding { return .comfortable }
            let walkSeconds = TimeInterval(route.minutes * 60)
            if walkSeconds > gap { return .insufficient }
            if gap - walkSeconds < Self.comfortBuffer { return .tight }
            return .comfortable
        }
        return gap < Self.fallbackTightGap ? .tight : .comfortable
    }

    var isTight: Bool { tightness != .comfortable }

    var summaryText: String {
        if let route {
            if route.isSameBuilding {
                return String(localized: "\(gapMinutes) min gap · Same building")
            }
            if tightness == .insufficient {
                return String(localized: "\(gapMinutes) min gap · ~\(route.minutes) min walk · Tight transfer")
            }
            if tightness == .tight {
                return String(localized: "\(gapMinutes) min gap · ~\(route.minutes) min walk · Tight")
            }
            return String(localized: "\(gapMinutes) min gap · ~\(route.minutes) min walk")
        }
        if isTight {
            return String(localized: "\(gapMinutes) min gap · Tight transfer")
        }
        return String(localized: "\(gapMinutes) min gap")
    }

    static func between(
        fromTitle: String, fromEnd: Date, fromPlace: String?,
        toTitle: String, toStart: Date, toPlace: String?
    ) -> ClassTransfer? {
        guard toStart >= fromEnd else { return nil }
        guard AcademicTerm.campusCalendar.isDate(fromEnd, inSameDayAs: toStart) else { return nil }
        let fromBuilding = fromPlace.flatMap(CampusBuilding.classroom)
        let toBuilding = toPlace.flatMap(CampusBuilding.classroom)
        let route: WalkRoute? =
            if let fromBuilding, let toBuilding, fromBuilding.id == toBuilding.id {
                WalkRoute(travelTime: 0, distanceMeters: 0, isSameBuilding: true)
            } else {
                nil
            }
        return ClassTransfer(
            fromTitle: fromTitle, toTitle: toTitle,
            fromPlace: fromPlace, toPlace: toPlace,
            fromEnd: fromEnd, toStart: toStart,
            fromBuilding: fromBuilding, toBuilding: toBuilding,
            route: route)
    }

    static func between(_ first: Schedule.Block, _ second: Schedule.Block) -> ClassTransfer? {
        let ordered = first.start <= second.start ? (first, second) : (second, first)
        guard ordered.1.start >= ordered.0.end else { return nil }
        return between(
            fromTitle: ordered.0.title, fromEnd: ordered.0.end, fromPlace: ordered.0.place,
            toTitle: ordered.1.title, toStart: ordered.1.start, toPlace: ordered.1.place)
    }

    /// Consecutive class or exam transfers on the same campus day within `maxGap`.
    static func consecutive(
        from entries: [AcademicWeek.Entry], maxGap: TimeInterval = defaultMaxGap
    ) -> [Int: ClassTransfer] {
        var result: [Int: ClassTransfer] = [:]
        var previousIndex: Int?
        for index in entries.indices {
            let entry = entries[index]
            guard entry.kind == .meeting || entry.kind == .exam, !entry.allDay else { continue }
            if let prev = previousIndex {
                let earlier = entries[prev]
                if let transfer = between(
                    fromTitle: earlier.title, fromEnd: earlier.end, fromPlace: earlier.place,
                    toTitle: entry.title, toStart: entry.start, toPlace: entry.place),
                    transfer.gap <= maxGap
                {
                    result[prev] = transfer
                }
            }
            previousIndex = index
        }
        return result
    }

    /// Resolves walking routes for a collection of transfers using the supplied route lookup.
    static func resolve(
        _ transfers: [ClassTransfer],
        lookup: @Sendable (CampusBuilding, CampusBuilding) async -> WalkRoute?
    ) async -> [ClassTransfer] {
        var resolved = transfers
        for index in resolved.indices {
            guard resolved[index].route == nil,
                let from = resolved[index].fromBuilding,
                let to = resolved[index].toBuilding
            else { continue }
            resolved[index].route = await lookup(from, to)
        }
        return resolved
    }
}

/// Computes and caches walking routes between campus buildings via Apple Maps directions.
actor CampusWalkRouter {
    static let shared = CampusWalkRouter()

    struct Pair: Hashable, Sendable {
        let first: String
        let second: String

        init(_ a: String, _ b: String) {
            if a <= b {
                first = a
                second = b
            } else {
                first = b
                second = a
            }
        }
    }

    private var cache: [Pair: WalkRoute] = [:]

    func route(from: CampusBuilding, to: CampusBuilding) async -> WalkRoute? {
        if from.id == to.id {
            return WalkRoute(travelTime: 0, distanceMeters: 0, isSameBuilding: true)
        }
        let pair = Pair(from.id, to.id)
        if let cached = cache[pair] { return cached }
        let request = MKDirections.Request()
        request.source = MKMapItem(
            location: CLLocation(latitude: from.latitude, longitude: from.longitude), address: nil)
        request.destination = MKMapItem(
            location: CLLocation(latitude: to.latitude, longitude: to.longitude), address: nil)
        request.transportType = .walking
        do {
            let response = try await MKDirections(request: request).calculate()
            guard let best = response.routes.min(by: { $0.expectedTravelTime < $1.expectedTravelTime }) else {
                return nil
            }
            let route = WalkRoute(
                travelTime: best.expectedTravelTime, distanceMeters: best.distance, isSameBuilding: false)
            cache[pair] = route
            return route
        } catch {
            return nil
        }
    }

    func resolve(_ transfers: [ClassTransfer]) async -> [String: WalkRoute] {
        let pairs = Set(
            transfers.compactMap { transfer -> (Pair, CampusBuilding, CampusBuilding)? in
                guard transfer.route == nil, let from = transfer.fromBuilding, let to = transfer.toBuilding else {
                    return nil
                }
                return (Pair(from.id, to.id), from, to)
            }.map(\.0))
        var buildingsByPair: [Pair: (CampusBuilding, CampusBuilding)] = [:]
        for transfer in transfers {
            guard let from = transfer.fromBuilding, let to = transfer.toBuilding else { continue }
            buildingsByPair[Pair(from.id, to.id)] = (from, to)
        }
        var routesByPair: [Pair: WalkRoute] = [:]
        for pair in pairs {
            guard let (from, to) = buildingsByPair[pair] else { continue }
            if let route = await route(from: from, to: to) {
                routesByPair[pair] = route
            }
        }
        var result: [String: WalkRoute] = [:]
        for transfer in transfers {
            if let route = transfer.route {
                result[transfer.id] = route
            } else if let from = transfer.fromBuilding, let to = transfer.toBuilding,
                let route = routesByPair[Pair(from.id, to.id)]
            {
                result[transfer.id] = route
            }
        }
        return result
    }
}
