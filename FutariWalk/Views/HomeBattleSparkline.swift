import SwiftUI

struct HomeBattleSparkline: View {
    var myValues: [Double?]
    var partnerValues: [Double?]
    var highlightedIndex: Int
    var domain: ClosedRange<Double>
    var topLabel: String
    var bottomLabel: String
    var myColor: Color = DS.ColorToken.homeTerracotta
    var partnerColor: Color = DS.ColorToken.homeSage
    var xAxisLabels: [String] = HomeDashboardMetrics.weekdayLabels

    private let axisWidth: CGFloat = 34
    private let plotHeight: CGFloat = 86

    var body: some View {
        VStack(spacing: DS.Space.xs) {
            HStack(alignment: .top, spacing: DS.Space.xs) {
                plot
                    .frame(height: plotHeight)
                axisLabels
                    .frame(width: axisWidth, height: plotHeight)
            }
            weekdayRow
        }
        .accessibilityIdentifier("chart_home_week_trend")
    }

    private var plot: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                guide(y: size.height * 0.18, width: size.width, dashed: true)
                guide(y: size.height * 0.82, width: size.width, dashed: false)
                line(values: partnerValues, in: size, color: partnerColor)
                line(values: myValues, in: size, color: myColor)
                endpoint(values: partnerValues, in: size, color: partnerColor)
                endpoint(values: myValues, in: size, color: myColor)
            }
        }
    }

    private var axisLabels: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(topLabel)
            Spacer(minLength: 0)
            Text(bottomLabel)
        }
        .font(.japanese(size: 10, weight: .medium))
        .monospacedDigit()
        .foregroundStyle(DS.ColorToken.homeMuted)
        .accessibilityIdentifier("label_home_chart_axis")
    }

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(xAxisLabels.enumerated()), id: \.offset) { index, label in
                Text(label)
                    .font(.japanese(size: 11, weight: index == highlightedIndex ? .semibold : .medium))
                    .foregroundStyle(index == highlightedIndex ? DS.ColorToken.homeInk : DS.ColorToken.homeMuted)
                    .frame(maxWidth: .infinity)
            }
            Color.clear.frame(width: axisWidth + DS.Space.xs)
        }
    }

    private func guide(y: CGFloat, width: CGFloat, dashed: Bool) -> some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: width, y: y))
        }
        .stroke(
            DS.ColorToken.homeGuide,
            style: StrokeStyle(lineWidth: 1, dash: dashed ? [3, 4] : [])
        )
    }

    private func line(values: [Double?], in size: CGSize, color: Color) -> some View {
        smoothPath(points: points(values, in: size))
            .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
    }

    private func endpoint(values: [Double?], in size: CGSize, color: Color) -> some View {
        let plotted = points(values, in: size)
        return Group {
            if let last = plotted.last {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                    .position(last)
            }
        }
    }

    private func points(_ values: [Double?], in size: CGSize) -> [CGPoint] {
        let count = max(values.count, 1)
        return values.enumerated().compactMap { index, value in
            guard let value else { return nil }
            let x = count == 1 ? size.width / 2 : size.width * CGFloat(index) / CGFloat(count - 1)
            return CGPoint(x: x, y: yPosition(value, height: size.height))
        }
    }

    private func yPosition(_ value: Double, height: CGFloat) -> CGFloat {
        let span = max(domain.upperBound - domain.lowerBound, 0.1)
        let ratio = (value - domain.lowerBound) / span
        let inset: CGFloat = 8
        let usable = max(height - inset * 2, 1)
        return inset + usable * CGFloat(1 - min(max(ratio, 0), 1))
    }

    private func smoothPath(points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        guard points.count > 1 else { return path }
        if points.count == 2 {
            path.addLine(to: points[1])
            return path
        }
        for index in 0..<(points.count - 1) {
            let p0 = points[max(index - 1, 0)]
            let p1 = points[index]
            let p2 = points[index + 1]
            let p3 = points[min(index + 2, points.count - 1)]
            let control1 = CGPoint(
                x: p1.x + (p2.x - p0.x) / 6,
                y: p1.y + (p2.y - p0.y) / 6
            )
            let control2 = CGPoint(
                x: p2.x - (p3.x - p1.x) / 6,
                y: p2.y - (p3.y - p1.y) / 6
            )
            path.addCurve(to: p2, control1: control1, control2: control2)
        }
        return path
    }
}

enum HomeBattleMode: String, CaseIterable, Identifiable {
    case weight
    case distance

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weight: return "体重"
        case .distance: return "距離"
        }
    }
}

