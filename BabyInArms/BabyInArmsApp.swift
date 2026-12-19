import SwiftUI

@main
struct BabyInArmsApp: App {
    @State private var controller = SessionController.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(controller)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @Environment(SessionController.self) private var controller

    var body: some View {
        if let active = controller.active {
            HoldingView(active: active)
        } else {
            HomeView()
        }
    }
}
