import BabyInArmsCore
import SwiftUI

extension HoldRecord {
    var name: LocalizedStringKey {
        switch self {
        case .longest: "最长的一次"
        case .shortest: "最快的一次"
        case .mostSquats: "蹲起最多"
        case .deepest: "蹲得最深"
        case .highestLift: "举得最高"
        }
    }

    /// The value the record is about, for the personal-bests list.
    func value(of session: HoldSession) -> String {
        switch self {
        case .longest, .shortest: Format.duration(session.duration)
        case .mostSquats: localized("\(session.squats ?? 0) 次")
        case .deepest: Format.degrees(session.matchingLevels?.deepest ?? 0)
        case .highestLift: Format.meters(session.liftMeters ?? 0)
        }
    }
}

extension SquatLevel {
    var name: LocalizedStringKey {
        switch self {
        case .light: "轻颠"
        case .half: "半蹲"
        case .deep: "深蹲"
        }
    }
}

extension TrendRange {
    var name: LocalizedStringKey {
        switch self {
        case .week: "周"
        case .month: "月"
        case .sixMonths: "6 个月"
        }
    }
}

extension TrendMetric {
    var name: LocalizedStringKey {
        switch self {
        case .time: "时长"
        case .squats: "蹲起"
        case .lift: "举高"
        }
    }

    func format(_ value: Double) -> String {
        switch self {
        case .time: Format.duration(value)
        case .squats: localized("\(Int(value.rounded())) 次")
        case .lift: Format.meters(value)
        }
    }
}

/// A small tag for a record a session set. Quiet on purpose: it notes, it does not cheer.
struct RecordTag: View {
    let record: HoldRecord

    var body: some View {
        Label(record.name, systemImage: "rosette")
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.yellow.opacity(0.15), in: Capsule())
            .foregroundStyle(.yellow)
    }
}
