import Foundation

enum Format {
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        if minutes < 1 { return localized("不到 1 分钟") }
        if minutes < 60 { return localized("\(minutes) 分钟") }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? localized("\(hours) 小时") : localized("\(hours) 小时 \(rest) 分钟")
    }

    static func kg(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1))) + " kg"
    }

    static func distance(_ meters: Double) -> String {
        meters < 1000
            ? localized("\(Int(meters.rounded())) 米")
            : localized("\((meters / 1000).formatted(.number.precision(.fractionLength(1)))) 公里")
    }

    /// Metres with one decimal, for how high the baby was lifted.
    static func meters(_ value: Double) -> String {
        localized("\(value.formatted(.number.precision(.fractionLength(1)))) 米")
    }

    static func degrees(_ value: Double) -> String {
        "\(Int(value.rounded()))°"
    }

    /// About 3 m a floor. Nil below one floor, where the comparison means nothing.
    static func floors(_ meters: Double) -> String? {
        let floors = Int((meters / 3).rounded())
        return floors >= 1 ? localized("相当于抱着宝宝爬了 \(floors) 层楼") : nil
    }
}
