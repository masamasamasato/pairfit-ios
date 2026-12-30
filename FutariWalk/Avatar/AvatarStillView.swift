import SwiftUI
import UIKit

/// 止め絵の線画アバター。まばたきと、ごく小さな呼吸・揺れだけを付ける。
struct AvatarStillView: View {
    var gender: Gender
    var stage: AvatarStage

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isOnScreen = false
    @State private var eyesClosed = false

    private var isActive: Bool {
        isOnScreen && scenePhase == .active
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
        .background(visibilityReader)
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

    private var visibilityReader: some View {
        GeometryReader { geo in
            Color.clear
                .preference(key: AvatarVisibleFrameKey.self, value: geo.frame(in: .global))
        }
        .onPreferenceChange(AvatarVisibleFrameKey.self) { frame in
            let screen = UIScreen.main.bounds
            isOnScreen = frame.width > 1 && frame.height > 1 && screen.intersects(frame)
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

private struct AvatarVisibleFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        value = nextValue()
    }
}
