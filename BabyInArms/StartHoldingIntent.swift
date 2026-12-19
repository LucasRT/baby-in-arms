import AppIntents

/// Lets Siri or the Action button start a session without hunting for a button in the dark.
struct StartHoldingIntent: AppIntent {
    static let title: LocalizedStringResource = "开始抱娃"
    static let description = IntentDescription("打开 app 并开始记录")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        await SessionController.shared.start()
        return .result()
    }
}

struct BabyInArmsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartHoldingIntent(),
            phrases: ["用\(.applicationName)开始抱娃", "\(.applicationName)开始"],
            shortTitle: "开始抱娃",
            systemImageName: "moon.fill"
        )
    }
}
