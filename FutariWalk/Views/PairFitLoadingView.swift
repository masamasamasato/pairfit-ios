import SwiftUI

struct PairFitBarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let width = rect.width * LoadingConst.barWidthRatio
        let insetY = rect.height * LoadingConst.barVerticalInsetRatio
        let bar = CGRect(
            x: rect.minX + rect.width * LoadingConst.barLeadingRatio,
            y: rect.minY + insetY,
            width: width,
            height: rect.height - insetY * 2
        )
        return Path(roundedRect: bar, cornerRadius: width / 2)
    }
}

struct PairFitArcShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(
            x: rect.minX + rect.width * LoadingConst.arcCenterXRatio,
            y: rect.minY + rect.height * LoadingConst.arcCenterYRatio
        )
        path.addArc(
            center: center,
            radius: rect.width * LoadingConst.arcRadiusRatio,
            startAngle: .degrees(LoadingConst.arcStartDegrees),
            endAngle: .degrees(LoadingConst.arcEndDegrees),
            clockwise: false
        )
        return path
    }
}

struct PairFitLoadingMark: View {
    var side: CGFloat
    var reduceMotion: Bool
    var startedAt: Date
    var usesDark: Bool = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { context in
            let elapsed = context.date.timeIntervalSince(startedAt)
            mark(elapsed: elapsed)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func mark(elapsed: TimeInterval) -> some View {
        let line = max(1.5, side * LoadingConst.arcLineRatio)
        if reduceMotion {
            let opacity = LoadingMotion.blinkOpacity(
                progress: LoadingMotion.cycleProgress(
                    elapsed: elapsed,
                    duration: LoadingConst.blinkDuration
                )
            )
            ZStack {
                PairFitBarShape()
                    .fill(barColor)
                PairFitArcShape()
                    .stroke(
                        Color(hex: LoadingConst.arcTerracottaHex),
                        style: StrokeStyle(lineWidth: line, lineCap: .round)
                    )
                    .opacity(opacity)
            }
        } else {
            let progress = LoadingMotion.cycleProgress(elapsed: elapsed)
            ZStack {
                PairFitBarShape()
                    .fill(barColor)
                PairFitArcShape()
                    .trim(from: 0, to: LoadingMotion.arcTrim(progress: progress))
                    .stroke(
                        Color(hex: LoadingConst.arcTerracottaHex),
                        style: StrokeStyle(lineWidth: line, lineCap: .round)
                    )
                    .opacity(LoadingMotion.arcOpacity(progress: progress))
            }
        }
    }

    private var barColor: Color {
        Color(hex: usesDark ? LoadingConst.barBlueOnDarkHex : LoadingConst.barBlueHex)
    }
}

struct PairFitLoadingView: View {
    var size: PairFitLoadingSize = .medium
    var message: String? = nil
    var usesDarkMessage: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var appearedAt = Date()
    @State private var revealed = false

    var body: some View {
        ZStack {
            if revealed {
                content
            } else {
                Color.clear
                    .frame(width: size.side, height: size.side)
            }
        }
        .task {
            appearedAt = Date()
            revealed = false
            let delay = LoadingConst.appearDelay
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            revealed = LoadingReveal.isVisible(elapsed: Date().timeIntervalSince(appearedAt))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LoadingAccessibility.label(message: message))
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityHidden(!revealed)
    }

    private var content: some View {
        VStack(spacing: DS.Space.sm) {
            PairFitLoadingMark(
                side: size.side,
                reduceMotion: reduceMotion,
                startedAt: appearedAt,
                usesDark: usesDarkMessage || colorScheme == .dark
            )
            if let message, !message.isEmpty {
                Text(message)
                    .font(DS.FontToken.caption)
                    .foregroundStyle(messageColor)
            }
        }
    }

    private var messageColor: Color {
        if usesDarkMessage || colorScheme == .dark {
            return Color.white.opacity(0.72)
        }
        return DS.ColorToken.textSecondary
    }
}

struct PairFitLoadingOverlay: View {
    var message: String? = LoadingConst.defaultMessage
    var forceDark: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            overlayBackground
                .ignoresSafeArea()
            PairFitLoadingView(size: .large, message: message, usesDarkMessage: isDark)
        }
        .accessibilityIdentifier("overlay_loading")
        .accessibilityAddTraits(.isModal)
    }

    private var isDark: Bool {
        forceDark || colorScheme == .dark
    }

    private var overlayBackground: Color {
        isDark ? Color(hex: LoadingConst.darkCanvasHex) : DS.ColorToken.canvas
    }
}

#if DEBUG
struct PairFitLoadingDemoView: View {
    var prefersDark: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: DS.Space.xl) {
                labeled("小", size: .small)
                labeled("中", size: .medium)
            }
            .padding(.top, DS.Space.xl)
            .padding(.bottom, DS.Space.lg)
            PairFitLoadingOverlay(message: LoadingConst.defaultMessage, forceDark: prefersDark)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(prefersDark ? Color(hex: LoadingConst.darkCanvasHex) : DS.ColorToken.canvas)
        .preferredColorScheme(prefersDark ? .dark : .light)
        .accessibilityIdentifier("screen_loading_demo")
    }

    private func labeled(_ title: String, size: PairFitLoadingSize) -> some View {
        VStack(spacing: DS.Space.sm) {
            Text(title)
                .font(DS.FontToken.caption)
                .foregroundStyle(prefersDark ? Color.white.opacity(0.72) : DS.ColorToken.textTertiary)
            PairFitLoadingView(size: size, usesDarkMessage: prefersDark)
        }
    }
}
#endif
