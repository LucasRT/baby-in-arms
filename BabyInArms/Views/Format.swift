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
}
