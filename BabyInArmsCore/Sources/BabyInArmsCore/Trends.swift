import Foundation

public enum TrendMetric: String, CaseIterable, Identifiable, Sendable {
    /// Seconds held.
    case time
    case squats
    /// Metres the baby was lifted.
    case lift

    public var id: String { rawValue }

    public func value(of session: HoldSession) -> Double {
        switch self {
        case .time: session.duration
        case .squats: Double(session.squats ?? 0)
        case .lift: session.liftMeters ?? 0
        }
    }
}

public enum TrendRange: String, CaseIterable, Identifiable, Sendable {
    /// The last 7 days, a bar per day.
    case week
    /// The last 30 days, a bar per day.
    case month
    /// The last 26 weeks, a bar per week showing the daily average.
    case sixMonths

    public var id: String { rawValue }

    var days: Int {
        switch self {
        case .week: 7
        case .month: 30
        case .sixMonths: 26 * 7
        }
    }
}

public struct TrendBar: Identifiable, Equatable, Sendable {
    /// Start of the day or week.
    public var date: Date
    /// Total for a day, or the average of the days with data for a week.
    public var value: Double
    public var id: Date { date }
}

/// Like the Health app's sleep chart: bars over time, and the average of the days with data.
public struct Trend: Equatable, Sendable {
    public var bars: [TrendBar]
    /// Average per day, over days that have any data. Nil when none do.
    public var dailyAverage: Double?
    public var start: Date
    /// Exclusive.
    public var end: Date

    public init(
        sessions: [HoldSession], metric: TrendMetric, range: TrendRange,
        now: Date = .now, calendar: Calendar = .current
    ) {
        let today = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        let start = calendar.date(byAdding: .day, value: 1 - range.days, to: today) ?? today
        self.end = end
        self.start = start

        var daily: [Date: Double] = [:]
        for session in sessions where session.start >= start && session.start < end {
            daily[calendar.startOfDay(for: session.start), default: 0] += metric.value(of: session)
        }
        let withData = daily.values
        dailyAverage = withData.isEmpty ? nil : withData.reduce(0, +) / Double(withData.count)

        let days = (0..<range.days).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        switch range {
        case .week, .month:
            bars = days.map { TrendBar(date: $0, value: daily[$0] ?? 0) }
        case .sixMonths:
            bars = stride(from: 0, to: days.count, by: 7).map { offset in
                let week = days[offset..<min(offset + 7, days.count)].compactMap { daily[$0] }
                let value = week.isEmpty ? 0 : week.reduce(0, +) / Double(week.count)
                return TrendBar(date: days[offset], value: value)
            }
        }
    }
}
