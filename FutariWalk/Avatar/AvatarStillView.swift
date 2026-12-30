import SwiftUI

enum AvatarVisibility {
    /// 切り抜き後の表示領域が、スクロールなどの表示領域と面積を持って交わるときだけ再生する。
    static func isPlaybackVisible(croppedFrame: CGRect, viewport: CGRect) -> Bool {
        guard croppedFrame.width > 1, croppedFrame.height > 1,
              viewport.width > 1, viewport.height > 1 else {
            return false
        }
        let intersection = croppedFrame.intersection(viewport)
        return intersection.width > 0.5 && intersection.height > 0.5
    }

    /// ホームと同じ切り抜きをしたとき、クロップ前キャンバスと切り抜き後の矩形。
    static func homeCroppedFrames(
        croppedOrigin: CGPoint,
        columnWidth: CGFloat
    ) -> (canvas: CGRect, cropped: CGRect) {
        let canvas = HomePairLayout.figureCanvasSide(columnWidth: columnWidth)
        let visibleHeight = HomePairLayout.figureVisibleHeight(columnWidth: columnWidth)
        let cropped = CGRect(
            x: croppedOrigin.x,
            y: croppedOrigin.y,
            width: columnWidth,
            height: visibleHeight
        )
        let canvasFrame = CGRect(
            x: croppedOrigin.x - (canvas - columnWidth) / 2,
            y: croppedOrigin.y - canvas * HomePairLayout.figureTopCropRatio,
            width: canvas,
            height: canvas
        )
        return (canvasFrame, cropped)
    }
}

/// 止め絵の線画アバター。まばたきと、ごく小さな呼吸・揺れだけを付ける。
struct AvatarStillView: View {
    var gender: Gender
    var stage: AvatarStage
    /// 親が切り抜き後の領域と表示領域の交差から渡す。未指定なら表示中とみなす。
    var isVisible: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isOnScreen = false
    @State private var eyesClosed = false

    private var isActive: Bool {
        isVisible && isOnScreen && scenePhase == .active
    }

    var body: some View {
        TimelineView(
            .animation(
                minimumInterval: 1.0 / 30.0,
                paused: !isActive || reduceMotion
            )
        ) { timeline in
            let pose = AvatarMotion.pose(
                gender: gender,
                time: timeline.date.timeIntervalSinceReferenceDate,
                reduceMotion: reduceMotion || !isActive
            )
            avatarImage
                .offset(y: pose.offsetY)
                .rotationEffect(.degrees(pose.rotationDegrees), anchor: .bottom)
        }
        .background(Color.white)
        .task(id: isActive) {
            await runBlinkLoop()
        }
        .onAppear { isOnScreen = true }
        .onDisappear {
            isOnScreen = false
            eyesClosed = false
        }
        .accessibilityIdentifier("avatar_canvas")
    }

    @ViewBuilder
    private var avatarImage: some View {
        if let image = AvatarCatalog.image(for: gender, stage: stage, blinking: eyesClosed) {
            Image(uiImage: image)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
        } else {
            Color.white
        }
    }

    @MainActor
    private func runBlinkLoop() async {
        eyesClosed = false
        guard isActive else { return }
        var rng = SystemRandomNumberGenerator()
        while !Task.isCancelled {
            let wait = AvatarMotion.nextBlinkInterval(using: &rng)
            try? await Task.sleep(nanoseconds: nanoseconds(wait))
            guard !Task.isCancelled, isActive else { return }
            await blinkOnce()
            if AvatarMotion.shouldDoubleBlink(using: &rng) {
                let gap = AvatarMotion.doubleBlinkDelay - AvatarMotion.blinkDuration
                if gap > 0 {
                    try? await Task.sleep(nanoseconds: nanoseconds(gap))
                }
                guard !Task.isCancelled, isActive else { return }
                await blinkOnce()
            }
        }
    }

    @MainActor
    private func blinkOnce() async {
        eyesClosed = true
        try? await Task.sleep(nanoseconds: nanoseconds(AvatarMotion.blinkDuration))
        eyesClosed = false
    }

    private func nanoseconds(_ seconds: TimeInterval) -> UInt64 {
        UInt64(max(seconds, 0) * 1_000_000_000)
    }
}

/// 切り抜き後のビューに付け、表示領域との交差を親へ返す。
struct AvatarCroppedVisibilityModifier: ViewModifier {
    var viewport: CGRect
    @Binding var isVisible: Bool

    func body(content: Content) -> some View {
        content.background(
            GeometryReader { geo in
                Color.clear
                    .preference(key: AvatarCroppedFrameKey.self, value: geo.frame(in: .global))
            }
        )
        .onPreferenceChange(AvatarCroppedFrameKey.self) { frame in
            guard viewport.width > 1, viewport.height > 1 else { return }
            isVisible = AvatarVisibility.isPlaybackVisible(croppedFrame: frame, viewport: viewport)
        }
    }
}

private struct AvatarCroppedFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        value = nextValue()
    }
}

extension View {
    func avatarCroppedVisibility(viewport: CGRect, isVisible: Binding<Bool>) -> some View {
        modifier(AvatarCroppedVisibilityModifier(viewport: viewport, isVisible: isVisible))
    }
}
