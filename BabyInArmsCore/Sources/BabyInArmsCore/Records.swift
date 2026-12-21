import Foundation

/// A personal record a session set. Longest shows how hard a night was; shortest shows the baby
/// learning to fall asleep. Neither is a goal.
public enum HoldRecord: String, CaseIterable, Codable, Sendable {
    case longest
    case shortest
    case mostSquats
    case deepest
    case highestLift
}

extension Sequence where Element == HoldSession {
    /// The records `session` set when it happened, compared with the sessions before it.
    /// Nothing counts as a record until there are a few sessions to compare with.
    public func records(setBy session: HoldSession) -> [HoldRecord] {
        let earlier = filter { $0.start < session.start && $0.id != session.id }
        guard earlier.count >= HoldRecords.minimumHistory else { return [] }
        var found: [HoldRecord] = []

        if session.duration > earlier.map(\.duration).max() ?? 0 {
            found.append(.longest)
        }
        let timed = earlier.filter { $0.duration >= HoldRecords.shortestCounted }
        if session.duration >= HoldRecords.shortestCounted, !timed.isEmpty,
           session.duration < timed.map(\.duration).min() ?? 0 {
            found.append(.shortest)
        }
        if let squats = session.squats, squats > 0, squats > earlier.compactMap(\.squats).max() ?? 0 {
            found.append(.mostSquats)
        }
        if let deepest = session.matchingLevels?.deepest, deepest > 0,
           deepest > earlier.compactMap(\.matchingLevels?.deepest).max() ?? 0 {
            found.append(.deepest)
        }
        if session.duration >= HoldRecords.shortestCounted,
           let lift = session.liftMeters, lift > 0, lift > earlier.compactMap(\.liftMeters).max() ?? 0 {
            found.append(.highestLift)
        }
        return found
    }
}

public enum HoldRecords {
    /// Sessions needed before records mean anything.
    public static let minimumHistory = 3
    /// Sessions shorter than this can't set the quickest or highest-lift record: they are taps by
    /// mistake or tests, not a bedtime. 1 minute while testing; Lucas wants 5 before release.
    public static let shortestCounted: TimeInterval = 1 * 60
}

extension HoldRecords {
    /// The session holding each record now, for a "personal bests" list.
    public static func holders(in sessions: [HoldSession]) -> [RecordHolder] {
        guard sessions.count >= minimumHistory else { return [] }
        var result: [RecordHolder] = []
        if let s = sessions.max(by: { $0.duration < $1.duration }) { result.append(RecordHolder(record: .longest, session: s)) }
        if let s = sessions.filter({ $0.duration >= shortestCounted }).min(by: { $0.duration < $1.duration }) {
            result.append(RecordHolder(record: .shortest, session: s))
        }
        if let s = sessions.max(by: { ($0.squats ?? 0) < ($1.squats ?? 0) }), (s.squats ?? 0) > 0 {
            result.append(RecordHolder(record: .mostSquats, session: s))
        }
        let deepest = sessions.max { ($0.matchingLevels?.deepest ?? 0) < ($1.matchingLevels?.deepest ?? 0) }
        if let s = deepest, (s.matchingLevels?.deepest ?? 0) > 0 { result.append(RecordHolder(record: .deepest, session: s)) }
        let lifted = sessions.filter { $0.duration >= shortestCounted }
        if let s = lifted.max(by: { ($0.liftMeters ?? 0) < ($1.liftMeters ?? 0) }), (s.liftMeters ?? 0) > 0 {
            result.append(RecordHolder(record: .highestLift, session: s))
        }
        return result
    }
}

public struct RecordHolder: Identifiable, Equatable, Sendable {
    public var record: HoldRecord
    public var session: HoldSession
    public var id: HoldRecord { record }
}
