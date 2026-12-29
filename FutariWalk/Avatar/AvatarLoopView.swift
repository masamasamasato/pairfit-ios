import AVFoundation
import SwiftUI
import UIKit

/// 操作バーなし・ミュート・自動無限ループの 2D アバター。
struct AvatarLoopView: UIViewRepresentable {
    var gender: Gender
    var stage: AvatarVideoStage

    func makeUIView(context: Context) -> AvatarLoopUIView {
        let view = AvatarLoopUIView()
        view.accessibilityIdentifier = "avatar_canvas"
        view.play(gender: gender, stage: stage)
        return view
    }

    func updateUIView(_ uiView: AvatarLoopUIView, context: Context) {
        uiView.play(gender: gender, stage: stage)
    }

    static func dismantleUIView(_ uiView: AvatarLoopUIView, coordinator: ()) {
        uiView.tearDown()
    }
}

final class AvatarLoopUIView: UIView {
    private let playerLayer = AVPlayerLayer()
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var currentGender: Gender?
    private var currentStage: AvatarVideoStage?
    private var observers: [NSObjectProtocol] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .white
        isOpaque = true
        playerLayer.backgroundColor = UIColor.white.cgColor
        playerLayer.videoGravity = .resizeAspect
        layer.addSublayer(playerLayer)

        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.player?.play()
        })
        observers.append(center.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.player?.play()
        })
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        tearDown()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
    }

    func play(gender: Gender, stage: AvatarVideoStage) {
        if currentGender == gender, currentStage == stage, player != nil {
            if player?.timeControlStatus != .playing {
                player?.play()
            }
            return
        }

        tearDown()

        guard let url = AvatarVideoCatalog.url(for: gender, stage: stage) else { return }

        let item = AVPlayerItem(url: url)
        let queue = AVQueuePlayer()
        queue.isMuted = true
        queue.volume = 0
        queue.actionAtItemEnd = .none
        queue.preventsDisplaySleepDuringVideoPlayback = false

        let nextLooper = AVPlayerLooper(player: queue, templateItem: item)
        playerLayer.player = queue
        playerLayer.videoGravity = .resizeAspect
        playerLayer.backgroundColor = UIColor.white.cgColor

        player = queue
        looper = nextLooper
        currentGender = gender
        currentStage = stage
        queue.play()
    }

    func tearDown() {
        looper?.disableLooping()
        player?.pause()
        player?.removeAllItems()
        playerLayer.player = nil
        looper = nil
        player = nil
        currentGender = nil
        currentStage = nil
    }
}
