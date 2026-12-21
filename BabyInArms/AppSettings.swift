import Foundation

enum SettingsKey {
    static let babyKg = "babyKg"
    static let parentKg = "parentKg"
    static let recordSensors = "recordSensors"
    static let language = "language"
}

enum AppSettings {
    /// 0 means not set yet.
    static var babyKg: Double { UserDefaults.standard.double(forKey: SettingsKey.babyKg) }
    /// 0 means the parent chose not to enter it; no energy estimate is shown then.
    static var parentKg: Double { UserDefaults.standard.double(forKey: SettingsKey.parentKg) }
}
