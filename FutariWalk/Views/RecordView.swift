import Charts
import SwiftUI

enum RecordDisplayMode: String, CaseIterable, Identifiable, Equatable {
    case chart
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chart: return "グラフ"
        case .history: return "履歴"
        }
    }

    static let `default`: RecordDisplayMode = .chart

    var showsChart: Bool { self == .chart }
    var showsHistory: Bool { self == .history }
}

struct RecordView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showWeightSheet = false
    @State private var mode: RecordDisplayMode = .default

    private var chartLogs: [WeightLog] {
        model.snapshot.weightLogs.sorted { $0.date < $1.date }
    }

    private var timelineLogs: [WeightLog] {
        model.snapshot.weightLogs.sorted { $0.date > $1.date }
    }

    private var chartYDomain: ClosedRange<Double> {
        let values = chartLogs.map(\.weightKg) + [model.snapshot.profile.weightKg, model.snapshot.profile.targetWeightKg]
        let minValue = (values.min() ?? 50) - 2
        let maxValue = (values.max() ?? 70) + 2
        return minValue...max(maxValue, minValue + 4)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                ScrollView {
                    VStack(alignment: .leading, spacing: DS.Space.lg) {
                        heroHeader
                        modePicker
                        if mode.showsChart {
                            chartSection
                        }
                        if mode.showsHistory {
                            timelineSection
                        }
                    }
                    .padding(.horizontal, DS.Space.screen)
                    .padding(.top, DS.Space.md)
                    .padding(.bottom, DS.Space.xl + DS.Space.xl + DS.Space.lg)
                }
                .dsScreenCanvas()

                DSFloatingPillButton(title: "体重を記録") {
                    showWeightSheet = true
                }
                .padding(.trailing, DS.Space.screen)
                .padding(.bottom, DS.Space.md)
                .accessibilityIdentifier("button_log_weight")

                if let message = model.statusMessage {
                    Text(message)
                        .font(DS.FontToken.cardTitle)
                        .padding(.horizontal, DS.Space.md)
                        .padding(.vertical, DS.Space.sm)
                        .background(DS.ColorToken.textPrimary.opacity(0.88))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .padding(.bottom, DS.Space.xl + DS.Space.md)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                model.statusMessage = nil
                            }
                        }
                }
            }
            .japaneseNavigationTitle("\(model.snapshot.profile.resolvedDisplayName)の記録")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showWeightSheet) {
                WeightRecordSheet(initialKg: model.snapshot.profile.weightKg) { kg in
                    model.recordWeight(kg)
                }
            }
        }
        .task {
            await model.loadWeights()
        }
        .accessibilityIdentifier("screen_record")
    }

    private var heroHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Space.sm) {
            DSKPIValue(
                value: String(format: "%.1f", model.snapshot.profile.weightKg),
                unit: "kg",
                font: DS.FontToken.displayHero,
                tint: DS.ColorToken.textPrimary
            )
            .accessibilityIdentifier("label_weight")
            Spacer()
            DSTrendPill(
                text: DashboardMetrics.trendPillText(delta: model.myMonthDeltaKg),
                tint: model.myMonthDeltaKg <= 0 ? DS.ColorToken.sage : DS.ColorToken.accent,
                fill: model.myMonthDeltaKg <= 0 ? DS.ColorToken.sageTint : DS.ColorToken.accentTint
            )
            .accessibilityIdentifier("badge_record_trend")
        }
    }

    private var modePicker: some View {
        Picker("表示", selection: $mode) {
            ForEach(RecordDisplayMode.allCases) { item in
                Text(item.title).tag(item)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("picker_record_mode")
    }

    private var chartSection: some View {
        let yDomain = chartYDomain
        return VStack(alignment: .leading, spacing: DS.Space.md) {
            Chart {
                ForEach(chartLogs) { log in
                    AreaMark(
                        x: .value("日付", log.date),
                        yStart: .value("下限", yDomain.lowerBound),
                        yEnd: .value("体重", log.weightKg)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                DS.ColorToken.accent.opacity(0.22),
                                DS.ColorToken.accent.opacity(0.02)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    LineMark(
                        x: .value("日付", log.date),
                        y: .value("体重", log.weightKg)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(DS.ColorToken.accent)
                    .lineStyle(StrokeStyle(lineWidth: DS.Stroke.chartLine, lineCap: .round, lineJoin: .round))
                    PointMark(
                        x: .value("日付", log.date),
                        y: .value("体重", log.weightKg)
                    )
                    .symbolSize(36)
                    .foregroundStyle(DS.ColorToken.accent)
                }
                RuleMark(y: .value("目標", model.snapshot.profile.targetWeightKg))
                    .foregroundStyle(DS.ColorToken.sage)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    .annotation(position: .top, alignment: .trailing, spacing: 6) {
                        Text("目標 \(PrivacySharing.formatKg(model.snapshot.profile.targetWeightKg))")
                            .font(DS.FontToken.caption)
                            .foregroundStyle(DS.ColorToken.sage)
                            .padding(.horizontal, DS.Space.xs)
                            .padding(.vertical, DS.Space.xxs)
                            .background(DS.ColorToken.sageTint)
                            .clipShape(Capsule())
                    }
            }
            .chartYScale(domain: yDomain)
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: DS.Stroke.hairline))
                        .foregroundStyle(DS.ColorToken.chartGrid)
                    AxisValueLabel {
                        if let kg = value.as(Double.self) {
                            Text(String(format: "%.0f", kg))
                                .font(DS.FontToken.caption)
                                .foregroundStyle(DS.ColorToken.textSecondary)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: DS.Stroke.hairline))
                        .foregroundStyle(DS.ColorToken.chartGrid)
                    AxisValueLabel {
                        if let date = value.as(Date.self) {
                            Text(date, format: .dateTime.month().day())
                                .font(DS.FontToken.caption)
                                .foregroundStyle(DS.ColorToken.textSecondary)
                        }
                    }
                }
            }
            .chartPlotStyle { plot in
                plot.padding(.top, DS.Space.sm)
            }
            .frame(height: 360)
            .accessibilityIdentifier("chart_weight")
        }
    }

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.md) {
            if timelineLogs.isEmpty {
                Text("\(model.snapshot.profile.resolvedDisplayName)の記録はまだありません")
                    .font(DS.FontToken.body)
                    .foregroundStyle(DS.ColorToken.textSecondary)
            } else {
                ForEach(Array(timelineLogs.enumerated()), id: \.element.id) { index, log in
                    HStack(alignment: .center, spacing: DS.Space.sm) {
                        VStack(spacing: 0) {
                            Circle()
                                .fill(index == 0 ? DS.ColorToken.accent : DS.ColorToken.hairline)
                                .frame(width: 8, height: 8)
                            if index < timelineLogs.count - 1 {
                                Rectangle()
                                    .fill(DS.ColorToken.hairline)
                                    .frame(width: 1, height: 32)
                            }
                        }
                        .frame(width: 12)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(log.date, format: .dateTime.month().day())
                                .font(DS.FontToken.cardTitle)
                                .foregroundStyle(DS.ColorToken.textPrimary)
                            Text(log.date, format: .dateTime.year())
                                .font(DS.FontToken.caption)
                                .foregroundStyle(DS.ColorToken.textTertiary)
                        }
                        Spacer()
                        Text(PrivacySharing.formatKg(log.weightKg))
                            .font(DS.FontToken.sectionTitle)
                            .monospacedDigit()
                            .foregroundStyle(DS.ColorToken.textPrimary)
                        if let delta = deltaFromPrevious(of: log) {
                            DSTrendPill(
                                text: DashboardMetrics.trendPillText(delta: delta),
                                tint: delta <= 0 ? DS.ColorToken.sage : DS.ColorToken.accent,
                                fill: delta <= 0 ? DS.ColorToken.sageTint : DS.ColorToken.accentTint
                            )
                        }
                    }
                    .padding(.vertical, DS.Space.xxs)
                    .contextMenu {
                        Button("削除", role: .destructive) {
                            model.deleteWeight(log)
                        }
                    }
                }
            }
        }
        .accessibilityIdentifier("list_weight_timeline")
    }

    private func deltaFromPrevious(of log: WeightLog) -> Double? {
        let ordered = chartLogs
        guard let index = ordered.firstIndex(where: { $0.id == log.id }), index > 0 else {
            return nil
        }
        return PrivacySharing.roundedTenth(log.weightKg - ordered[index - 1].weightKg)
    }
}
