import SwiftUI

struct SettingsView: View {
    @Environment(SessionController.self) private var controller
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.babyKg) private var babyKg = 0.0
    @AppStorage(SettingsKey.parentKg) private var parentKg = 0.0
    @AppStorage(SettingsKey.recordSensors) private var recordSensors = false
    @AppStorage(SettingsKey.language) private var language = AppLanguage.system

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    WeightField(title: "宝宝体重", value: $babyKg)
                } footer: {
                    Text("长大了记得回来改。以前的记录会保留当时的体重。")
                }
                Section {
                    WeightField(title: "你的体重（可不填）", value: $parentKg)
                } footer: {
                    Text("只用来估算热量。不填就不显示热量。")
                }
                Section {
                    Picker("语言", selection: $language) {
                        ForEach(AppLanguage.allCases) { option in
                            option.name.tag(option)
                        }
                    }
                }
                Section {
                    Text("所有数据只存在这部手机上，不上传。")
                        .foregroundStyle(.secondary)
                } footer: {
                    Text("“健康”权限只用来在锁屏时继续记录，目前不会往“健康”里写入数据。")
                }
                #if DEBUG
                Section("开发") {
                    Toggle("录制传感器数据", isOn: $recordSensors)
                }
                #endif
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: finish)
                        .disabled(babyKg <= 0)
                }
            }
        }
        .interactiveDismissDisabled(babyKg <= 0)
    }

    private func finish() {
        Task {
            await controller.requestPermissions()
            dismiss()
        }
    }
}

/// Parses on every keystroke: the decimal pad has no return key to commit a formatted field.
private struct WeightField: View {
    let title: LocalizedStringKey
    @Binding var value: Double
    @State private var text = ""

    var body: some View {
        LabeledContent(title) {
            HStack {
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                Text("kg").foregroundStyle(.secondary)
            }
        }
        .onAppear {
            if value > 0 { text = value.formatted(.number.grouping(.never).precision(.fractionLength(0...1))) }
        }
        .onChange(of: text) { _, new in
            let number = Double(new.replacingOccurrences(of: ",", with: ".")) ?? 0
            value = (0...300).contains(number) ? number : 0
        }
    }
}
