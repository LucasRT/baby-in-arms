import BabyInArmsCore
import SwiftUI

/// Time first, movement second, energy last. It looks back; it never asks for more.
struct SummaryView: View {
    @State private var session: HoldSession
    @Environment(SessionController.self) private var controller
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.parentKg) private var parentKg = 0.0
    /// Read so that strings built outside `Text` redraw when the language changes.
    @AppStorage(SettingsKey.language) private var language = AppLanguage.system

    init(session: HoldSession) {
        _session = State(initialValue: session)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("抱了 \(Format.kg(session.babyKg)) 的宝宝")
                            .foregroundStyle(.secondary)
                        Text(Format.duration(session.duration))
                            .font(.largeTitle.bold())
                        Text("辛苦了。")
                    }
                    .padding(.vertical, 8)
                }

                Section {
                    if let steps = session.steps, steps > 0 {
                        LabeledContent("走了", value: walkText(steps: steps))
                    }
                    Stepper(value: squats, in: 0...999) {
                        LabeledContent("深蹲", value: localized("约 \(session.squats ?? 0) 个"))
                    }
                } footer: {
                    Text(session.hasMovement
                        ? "深蹲是根据大腿动作估算的，不准可以改。慢慢爬楼梯可能被算进去。"
                        : "手机好像没在身上，所以只记了时间。")
                }

                if let energy = EnergyEstimate(session: session, parentKg: parentKg) {
                    Section {
                        LabeledContent("消耗", value: localized("约 \(energy.roundedKcal) 千卡"))
                        LabeledContent("相当于快走", value: localized("约 \(Int(energy.briskWalkMinutes.rounded())) 分钟"))
                        if let squats = session.squats, squats > 0 {
                            LabeledContent("力量部分", value: localized("\(Format.kg(session.babyKg)) 负重深蹲 \(squats) 个"))
                        }
                    } footer: {
                        Text("粗略估算，仅供留念，不是医疗或健身建议。")
                    }
                }

                #if DEBUG
                if controller.recordingURL != nil || controller.diagnostics != nil {
                    Section("开发") {
                        if let report = controller.diagnostics {
                            Text(report)
                                .font(.caption.monospaced())
                                .textSelection(.enabled)
                        }
                        if let url = controller.recordingURL {
                            ShareLink("导出传感器 CSV", item: url)
                        }
                    }
                }
                #endif
            }
            .navigationTitle(Text(session.start, format: .dateTime.month().day().weekday()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("好") { dismiss() }
                }
            }
        }
    }

    private var squats: Binding<Int> {
        Binding(
            get: { session.squats ?? 0 },
            set: {
                session.squats = $0
                controller.save(session)
            }
        )
    }

    private func walkText(steps: Int) -> String {
        guard let meters = session.distanceMeters, meters > 0 else { return localized("约 \(steps) 步") }
        return localized("约 \(steps) 步，\(Format.distance(meters))")
    }
}
