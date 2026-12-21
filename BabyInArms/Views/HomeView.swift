import BabyInArmsCore
import SwiftUI

struct HomeView: View {
    @Environment(SessionController.self) private var controller
    @AppStorage(SettingsKey.babyKg) private var babyKg = 0.0
    /// Read so that strings built outside `Text` redraw when the language changes.
    @AppStorage(SettingsKey.language) private var language = AppLanguage.system
    @State private var showsSettings = false

    var body: some View {
        @Bindable var controller = controller
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("这个月抱了宝宝")
                            .foregroundStyle(.secondary)
                        Text(monthTotal)
                            .font(.largeTitle.bold())
                    }
                    .padding(.vertical, 8)
                    Button(action: start) {
                        Text("开始抱娃")
                            .font(.title3.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                } footer: {
                    Text("点开始后锁屏，放进裤子前兜。没有口袋也行，会只记时间。")
                }

                if !controller.sessions.isEmpty {
                    Section {
                        NavigationLink {
                            TrendsView()
                        } label: {
                            Label("趋势", systemImage: "chart.bar.xaxis")
                        }
                    }

                    Section("记录") {
                        ForEach(controller.sessions) { session in
                            Button { controller.finished = session } label: {
                                SessionRow(session: session, hasRecord: !controller.records(of: session).isEmpty)
                            }
                            .foregroundStyle(.primary)
                        }
                        .onDelete { offsets in
                            let removed = offsets.map { controller.sessions[$0] }
                            for session in removed { controller.delete(session) }
                        }
                    }
                }
            }
            .navigationTitle("Baby in Arms")
            .toolbar {
                Button("设置", systemImage: "gearshape") { showsSettings = true }
            }
            .sheet(isPresented: $showsSettings) { SettingsView() }
            .sheet(item: $controller.finished) { SummaryView(session: $0) }
        }
        .onAppear { if babyKg <= 0 { showsSettings = true } }
    }

    private var monthTotal: String {
        let total = controller.sessions.inMonth(of: .now).totalDuration
        return total > 0 ? Format.duration(total) : localized("还没有记录")
    }

    private func start() {
        if babyKg > 0 {
            Task { await controller.start() }
        } else {
            showsSettings = true
        }
    }
}

private struct SessionRow: View {
    let session: HoldSession
    let hasRecord: Bool
    @AppStorage(SettingsKey.language) private var language = AppLanguage.system

    var body: some View {
        HStack {
            Text(session.start, format: .dateTime.month().day().hour().minute())
            if hasRecord {
                Image(systemName: "rosette")
                    .foregroundStyle(.yellow)
                    .accessibilityLabel(Text("新纪录"))
            }
            Spacer()
            Text(Format.duration(session.duration))
                .foregroundStyle(.secondary)
        }
    }
}
