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
                        if !records.isEmpty {
                            // Wraps onto a second line on small screens.
                            ViewThatFits(in: .horizontal) {
                                HStack { recordTags }
                                VStack(alignment: .leading) { recordTags }
                            }
                            .padding(.top, 4)
                        }
                    }
                    .padding(.vertical, 8)
                }

                Section {
                    if let steps = session.steps, steps > 0 {
                        LabeledContent("走了", value: walkText(steps: steps))
                    }
                    Stepper(value: squats, in: 0...999) {
                        LabeledContent("蹲起", value: localized("约 \(session.squats ?? 0) 次"))
                    }
                    if let levels = session.matchingLevels, levels.total > 0 {
                        LabeledContent("其中") {
                            Text(levelsText(levels))
                        }
                        LabeledContent("最深一次", value: Format.degrees(levels.deepest))
                    }
                    if let lift = session.liftMeters, lift > 0 {
                        LabeledContent {
                            Text(Format.meters(lift))
                        } label: {
                            Text("举高宝宝")
                            if let floors = Format.floors(lift) { Text(floors) }
                        }
                    }
                } footer: {
                    Text(session.hasMovement
                        ? "蹲起是根据大腿动作估算的，深浅都算，不准可以改。爬楼梯可能被算进去。"
                        : "手机好像没在身上，所以只记了时间。")
                }

                if let energy = EnergyEstimate(session: session, parentKg: parentKg) {
                    Section {
                        LabeledContent("消耗", value: localized("约 \(energy.roundedKcal) 千卡"))
                        LabeledContent("相当于快走", value: localized("约 \(Int(energy.briskWalkMinutes.rounded())) 分钟"))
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

    /// Records as they stood when this session happened.
    private var records: [HoldRecord] { controller.records(of: session) }

    @ViewBuilder private var recordTags: some View {
        ForEach(records, id: \.self) { RecordTag(record: $0) }
    }

    private func levelsText(_ levels: SquatSummary) -> String {
        localized("深蹲 \(levels.deep) · 半蹲 \(levels.half) · 轻颠 \(levels.light)")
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
