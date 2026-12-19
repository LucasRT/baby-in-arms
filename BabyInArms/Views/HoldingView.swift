import SwiftUI

/// Black on purpose: no animation, no sound, no vibration. A baby is falling asleep.
struct HoldingView: View {
    let active: ActiveSession
    @Environment(SessionController.self) private var controller
    @State private var showsTime = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 16) {
                if showsTime {
                    Text(active.start, style: .timer)
                        .font(.system(size: 44, weight: .light))
                        .monospacedDigit()
                }
                Text("长按屏幕结束")
                    .font(.footnote)
                if controller.runsWhenLocked == false {
                    Text("没有“健康”权限，请不要锁屏，否则深蹲会漏记。")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                }
            }
            .foregroundStyle(.white.opacity(0.28))
            .padding(32)
        }
        .contentShape(Rectangle())
        .onTapGesture { showsTime.toggle() }
        .onLongPressGesture(minimumDuration: 1.2) { end() }
        .accessibilityAction(named: "结束") { end() }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }

    private func end() {
        Task { await controller.stop() }
    }
}
