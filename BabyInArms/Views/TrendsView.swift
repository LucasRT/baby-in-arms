import BabyInArmsCore
import Charts
import SwiftUI

/// Laid out like the Health app's sleep chart: pick a range, read the average, touch a bar for
/// its day. It shows how things are going; it sets no goal and draws no comparisons.
struct TrendsView: View {
    @Environment(SessionController.self) private var controller
    /// Read so that strings built outside `Text` redraw when the language changes.
    @AppStorage(SettingsKey.language) private var language = AppLanguage.system
    @State private var range = TrendRange.week
    @State private var metric = TrendMetric.time
    @State private var selected: Date?

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("范围", selection: $range) {
                        ForEach(TrendRange.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Picker("指标", selection: $metric) {
                        ForEach(TrendMetric.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    header
                    chart
                        .frame(height: 220)
                }
                .padding(.vertical, 8)
            }

            let holders = HoldRecords.holders(in: controller.sessions)
            if !holders.isEmpty {
                Section {
                    ForEach(holders) { holder in
                        Button { controller.finished = holder.session } label: {
                            LabeledContent {
                                VStack(alignment: .trailing) {
                                    Text(holder.record.value(of: holder.session))
                                    Text(holder.session.start, format: .dateTime.year().month().day())
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            } label: {
                                Label(holder.record.name, systemImage: "rosette")
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                } header: {
                    Text("纪录")
                } footer: {
                    Text("最长的一次是最辛苦的一晚，最快的一次是宝宝长大了一点。")
                }
            }
        }
        .navigationTitle("趋势")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: range) { selected = nil }
        .onChange(of: metric) { selected = nil }
    }

    private var trend: Trend {
        Trend(sessions: controller.sessions, metric: metric, range: range)
    }

    private var unit: Calendar.Component { range == .sixMonths ? .weekOfYear : .day }

    /// The bar under the finger, if any.
    private var selectedBar: TrendBar? {
        guard let selected else { return nil }
        let calendar = Calendar.current
        return trend.bars.first { calendar.isDate($0.date, equalTo: selected, toGranularity: unit) }
    }

    @ViewBuilder private var header: some View {
        let trend = trend
        VStack(alignment: .leading, spacing: 2) {
            if let bar = selectedBar {
                Text(range == .sixMonths ? "当周日均" : "当天")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(metric.format(bar.value))
                    .font(.title.bold())
                Text(bar.date, format: .dateTime.month().day())
                    .foregroundStyle(.secondary)
            } else {
                Text("日均")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(trend.dailyAverage.map(metric.format) ?? localized("没有数据"))
                    .font(.title.bold())
                Text(dateRange(trend))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var chart: some View {
        let trend = trend
        return Chart {
            ForEach(trend.bars) { bar in
                BarMark(
                    x: .value("日期", bar.date, unit: unit),
                    y: .value("数值", plotted(bar.value))
                )
                .foregroundStyle(selectedBar == nil || selectedBar == bar ? Color.accentColor : .gray.opacity(0.4))
                .cornerRadius(3)
            }
            if let average = trend.dailyAverage, selectedBar == nil {
                RuleMark(y: .value("日均", plotted(average)))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary)
            }
        }
        .chartXSelection(value: $selected)
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let number = value.as(Double.self) { Text(axisLabel(number)) }
                }
            }
        }
        .chartXAxis {
            switch range {
            case .week: AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow)) }
            case .month: AxisMarks(values: .stride(by: .day, count: 7)) { _ in AxisValueLabel(format: .dateTime.day()) }
            case .sixMonths: AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.abbreviated)) }
            }
        }
    }

    /// Time is plotted in hours, so the axis reads in hours; the rest as they are.
    private func plotted(_ value: Double) -> Double {
        metric == .time ? value / 3600 : value
    }

    private func axisLabel(_ value: Double) -> String {
        switch metric {
        case .time: localized("\(value.formatted(.number.precision(.fractionLength(0...1)))) 小时")
        case .squats: value.formatted(.number.precision(.fractionLength(0)))
        case .lift: localized("\(value.formatted(.number.precision(.fractionLength(0...1)))) 米")
        }
    }

    private func dateRange(_ trend: Trend) -> String {
        let last = trend.end.addingTimeInterval(-1)
        return (trend.start..<last).formatted(.interval.month().day())
    }
}
