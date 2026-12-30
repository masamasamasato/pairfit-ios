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

/// 服・ポーズ違いの静止画をクロスフェードで切り替えるアバター。
struct AvatarStillView: View {
    var gender: Gender
    var stage: AvatarStage
    /// 親が切り抜き後の領域と表示領域の交差から渡す。未指定なら表示中とみなす。
    var isVisible: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isOnScreen = false
    @State private var images: [UIImage?] = Array(repeating: nil, count: AvatarPlaybackConst.variantCount)
    @State private var bottomImage: UIImage?
    @State private var topImage: UIImage?
    @State private var topOpacity = 0.0
    @State private var currentIndex = 0
    @State private var loadedKey = ""

    private var identityKey: String {
        "\(gender.rawValue)-\(stage.rawValue)"
    }

    private var canAdvance: Bool {
        AvatarPlaybackConst.shouldAdvance(
            reduceMotion: reduceMotion,
            isVisible: isVisible,
            isOnScreen: isOnScreen,
            isSceneActive: scenePhase == .active
        )
    }

    private var playbackID: String {
        "\(identityKey)-\(canAdvance)"
    }

    var body: some View {
        ZStack {
            avatarImage(bottomImage)
            avatarImage(topImage)
                .opacity(topOpacity)
        }
        .task(id: playbackID) {
            await runPlayback()
        }
        .onAppear { isOnScreen = true }
        .onDisappear { isOnScreen = false }
        .accessibilityIdentifier("avatar_canvas")
    }

    @ViewBuilder
    private func avatarImage(_ image: UIImage?) -> some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
        }
    }

    @MainActor
    private func runPlayback() async {
        if loadedKey != identityKey {
            images = Array(repeating: nil, count: AvatarPlaybackConst.variantCount)
            currentIndex = 0
            bottomImage = nil
            topImage = nil
            topOpacity = 0
            loadedKey = identityKey
        }
        await loadVariant(at: currentIndex)
        guard !Task.isCancelled, loadedKey == identityKey else { return }
        bottomImage = images[currentIndex]
        topImage = nil
        topOpacity = 0
        guard !Task.isCancelled, canAdvance else { return }
        await loadIndexes(AvatarPlaybackConst.indexesToLoad(canAdvance: canAdvance, currentIndex: currentIndex))
        guard !Task.isCancelled, canAdvance else { return }

        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: nanoseconds(AvatarPlaybackConst.holdDuration))
            guard !Task.isCancelled, canAdvance else { return }

            let next = AvatarPlaybackConst.nextIndex(after: currentIndex)
            await loadVariant(at: next)
            guard !Task.isCancelled, canAdvance, let nextImage = images[next] else { return }

            topImage = nextImage
            topOpacity = 0
            withAnimation(.linear(duration: AvatarPlaybackConst.fadeDuration)) {
                topOpacity = 1
            }
            try? await Task.sleep(nanoseconds: nanoseconds(AvatarPlaybackConst.fadeDuration))
            guard !Task.isCancelled else { return }

            bottomImage = nextImage
            topImage = nil
            topOpacity = 0
            currentIndex = next
        }
    }

    @MainActor
    private func loadIndexes(_ indexes: [Int]) async {
        for index in indexes where images[index] == nil {
            await loadVariant(at: index)
            if Task.isCancelled { return }
        }
    }

    @MainActor
    private func loadVariant(at index: Int) async {
        guard images[index] == nil else { return }
        let startedKey = identityKey
        let gender = gender
        let stage = stage
        let loaded = await Task.detached(priority: .userInitiated) {
            AvatarCatalog.image(for: gender, stage: stage, index: index)
        }.value
        guard AvatarPlaybackConst.shouldApplyDecodedImage(
            startedKey: startedKey,
            currentKey: identityKey,
            isCancelled: Task.isCancelled
        ) else { return }
        images[index] = loaded
        if index == currentIndex, bottomImage == nil {
            bottomImage = loaded
        }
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
