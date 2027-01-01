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

enum AvatarCatalogImageLoader {
    static func load(gender: Gender, stage: AvatarStage, index: Int) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            AvatarCatalog.image(for: gender, stage: stage, index: index)
        }.value
    }
}

/// 再生開始時の画像読み込み。停止中は現在の1枚だけをローダーへ渡す。
/// 配列の読み書きは MainActor に閉じ、デコードだけを呼び出し側の detached ローダーへ任せる。
@MainActor
final class AvatarStillImageCache {
    typealias Loader = (Gender, AvatarStage, Int) async -> UIImage?

    private let loader: Loader
    private(set) var images: [UIImage?]
    private var loadedGender: Gender?
    private var loadedStage: AvatarStage?

    init(loader: @escaping Loader = AvatarCatalogImageLoader.load) {
        self.loader = loader
        self.images = Array(repeating: nil, count: AvatarPlaybackConst.variantCount)
    }

    /// 表示開始時の読み込み。停止中は現在の1枚だけ、再生中は残りも先読みする。
    func prepareForDisplay(
        canAdvance: Bool,
        currentIndex: Int,
        gender: Gender,
        stage: AvatarStage
    ) async {
        await load(index: currentIndex, gender: gender, stage: stage)
        await continueAfterCurrentImage(
            canAdvance: canAdvance,
            currentIndex: currentIndex,
            gender: gender,
            stage: stage
        )
    }

    /// 現在画像を出したあと、再生中だけ次の2枚を先読みする。停止中は現在の1枚以外を解放する。
    func continueAfterCurrentImage(
        canAdvance: Bool,
        currentIndex: Int,
        gender: Gender,
        stage: AvatarStage
    ) async {
        guard canAdvance, !Task.isCancelled else {
            releaseImages(outside: [currentIndex], gender: gender, stage: stage)
            return
        }
        await loadRequired(
            canAdvance: true,
            currentIndex: currentIndex,
            gender: gender,
            stage: stage
        )
    }

    func loadRequired(
        canAdvance: Bool,
        currentIndex: Int,
        gender: Gender,
        stage: AvatarStage
    ) async {
        for index in AvatarPlaybackConst.indexesToLoad(canAdvance: canAdvance, currentIndex: currentIndex) {
            guard !Task.isCancelled else { return }
            await load(index: index, gender: gender, stage: stage)
        }
        guard !Task.isCancelled else { return }
        releaseImages(outside: AvatarPlaybackConst.indexesToLoad(canAdvance: canAdvance, currentIndex: currentIndex), gender: gender, stage: stage)
    }

    func load(index: Int, gender: Gender, stage: AvatarStage) async {
        guard !Task.isCancelled else { return }
        guard images.indices.contains(index), images[index] == nil else { return }
        let loaded = await loader(gender, stage, index)
        guard !Task.isCancelled else { return }
        guard images[index] == nil else { return }
        images[index] = loaded
        loadedGender = gender
        loadedStage = stage
    }

    func releaseAll() {
        guard let loadedGender, let loadedStage else { return }
        releaseImages(outside: [], gender: loadedGender, stage: loadedStage)
    }

    func releaseImages(outside kept: [Int], gender: Gender, stage: AvatarStage) {
        let keep = Set(kept)
        for index in images.indices where !keep.contains(index) {
            guard images[index] != nil else { continue }
            images[index] = nil
            AvatarCatalog.release(for: gender, stage: stage, index: index)
        }
    }

    var loadedCount: Int {
        images.compactMap { $0 }.count
    }
}

/// 服・ポーズ違いの静止画をクロスフェードで切り替えるアバター。
struct AvatarStillView: View {
    var gender: Gender
    var stage: AvatarStage
    /// 親が切り抜き後の領域と表示領域の交差から渡す。未指定なら表示中とみなす。
    var isVisible: Bool = true
    /// 上の画像の下に敷く色。ホームとウェルカムは canvas、プロフィールは avatarSurface。
    var fadeBackground: Color = DS.ColorToken.canvas
    var imageLoader: AvatarStillImageCache.Loader = AvatarCatalogImageLoader.load

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isOnScreen = false
    @State private var imageCache: AvatarStillImageCache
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

    init(
        gender: Gender,
        stage: AvatarStage,
        isVisible: Bool = true,
        fadeBackground: Color = DS.ColorToken.canvas,
        imageLoader: @escaping AvatarStillImageCache.Loader = AvatarCatalogImageLoader.load
    ) {
        self.gender = gender
        self.stage = stage
        self.isVisible = isVisible
        self.fadeBackground = fadeBackground
        self.imageLoader = imageLoader
        _imageCache = State(initialValue: AvatarStillImageCache(loader: imageLoader))
    }

    var body: some View {
        ZStack {
            avatarImage(bottomImage)
            ZStack {
                fadeBackground
                avatarImage(topImage)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
            imageCache.releaseAll()
            imageCache = AvatarStillImageCache(loader: imageLoader)
            currentIndex = 0
            bottomImage = nil
            topImage = nil
            topOpacity = 0
            loadedKey = identityKey
        }
        let cache = imageCache
        let startedKey = identityKey
        await cache.load(index: currentIndex, gender: gender, stage: stage)
        guard AvatarPlaybackConst.shouldApplyDecodedImage(
            startedKey: startedKey,
            currentKey: identityKey,
            isCancelled: Task.isCancelled
        ), cache === imageCache else { return }
        bottomImage = cache.images[currentIndex]
        topImage = nil
        topOpacity = 0
        guard !Task.isCancelled else { return }
        await cache.continueAfterCurrentImage(
            canAdvance: canAdvance,
            currentIndex: currentIndex,
            gender: gender,
            stage: stage
        )
        guard AvatarPlaybackConst.shouldApplyDecodedImage(
            startedKey: startedKey,
            currentKey: identityKey,
            isCancelled: Task.isCancelled
        ), cache === imageCache, canAdvance else {
            commitFadeIfNeeded(nextIndex: nil, cache: cache)
            return
        }

        while !Task.isCancelled {
            await cache.loadRequired(
                canAdvance: true,
                currentIndex: currentIndex,
                gender: gender,
                stage: stage
            )
            guard !Task.isCancelled, canAdvance, cache === imageCache else {
                commitFadeIfNeeded(nextIndex: nil, cache: cache)
                return
            }
            try? await Task.sleep(nanoseconds: nanoseconds(AvatarPlaybackConst.holdDuration))
            guard !Task.isCancelled, canAdvance else {
                commitFadeIfNeeded(nextIndex: nil, cache: cache)
                return
            }

            let next = AvatarPlaybackConst.nextIndex(after: currentIndex)
            await loadVariant(at: next)
            guard let nextImage = cache.images[next] else { return }
            guard !Task.isCancelled, canAdvance else {
                commitFadeIfNeeded(nextIndex: next, cache: cache, image: nextImage)
                return
            }

            topImage = nextImage
            topOpacity = 0
            withAnimation(.easeInOut(duration: AvatarPlaybackConst.fadeDuration)) {
                topOpacity = 1
            }
            try? await Task.sleep(nanoseconds: nanoseconds(AvatarPlaybackConst.fadeDuration))
            guard !Task.isCancelled, canAdvance else {
                commitFadeIfNeeded(nextIndex: next, cache: cache, image: nextImage)
                return
            }

            finishTransition(to: next, image: nextImage, cache: cache)
        }
        commitFadeIfNeeded(nextIndex: nil, cache: cache)
    }

    @MainActor
    private func finishTransition(to next: Int, image: UIImage, cache: AvatarStillImageCache) {
        bottomImage = image
        topImage = nil
        topOpacity = 0
        currentIndex = next
        cache.releaseImages(
            outside: AvatarPlaybackConst.indexesToLoad(canAdvance: canAdvance, currentIndex: next),
            gender: gender,
            stage: stage
        )
    }

    /// フェード中に止まったら、次の画像で表示を確定する。
    @MainActor
    private func commitFadeIfNeeded(nextIndex: Int?, cache: AvatarStillImageCache, image: UIImage? = nil) {
        guard loadedKey == identityKey, cache === imageCache else { return }
        if let nextIndex, let image = image ?? topImage ?? cache.images[nextIndex] {
            finishTransition(to: nextIndex, image: image, cache: cache)
        } else if let topImage {
            bottomImage = topImage
            self.topImage = nil
            topOpacity = 0
        }
    }

    @MainActor
    private func loadVariant(at index: Int) async {
        let cache = imageCache
        let startedKey = identityKey
        await cache.load(index: index, gender: gender, stage: stage)
        guard AvatarPlaybackConst.shouldApplyDecodedImage(
            startedKey: startedKey,
            currentKey: identityKey,
            isCancelled: Task.isCancelled
        ), cache === imageCache else { return }
        if index == currentIndex, bottomImage == nil {
            bottomImage = cache.images[index]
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
