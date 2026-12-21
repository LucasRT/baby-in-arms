import Foundation
import SwiftUI

/// The language picked in Settings. `system` follows iOS, including the per-app language in the iOS Settings app.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case chinese = "zh-Hans"
    case english = "en"

    var id: String { rawValue }

    static var current: AppLanguage {
        UserDefaults.standard.string(forKey: SettingsKey.language).flatMap(AppLanguage.init) ?? .system
    }

    /// Each language is named in itself, so it can be found even when the rest of the screen can't be read.
    var name: Text {
        switch self {
        case .system: Text("跟随系统")
        case .chinese: Text(verbatim: "中文")
        case .english: Text(verbatim: "English")
        }
    }

    /// Keeps the region from iOS, so dates and numbers stay in the format the parent is used to.
    var locale: Locale {
        guard self != .system else { return .current }
        var components = Locale.Components(locale: .current)
        components.languageComponents = Locale.Language.Components(identifier: rawValue)
        return Locale(components: components)
    }

    fileprivate var bundle: Bundle {
        let code = self == .system ? Bundle.main.preferredLocalizations.first ?? "zh-Hans" : rawValue
        return Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
}

/// For strings that are not shown through `Text`, which follows `\.locale` on its own.
func localized(_ key: String.LocalizationValue) -> String {
    let language = AppLanguage.current
    return String(localized: key, bundle: language.bundle, locale: language.locale)
}
