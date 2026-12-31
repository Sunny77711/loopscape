import SwiftUI
import AVFoundation
import AppKit

struct WallpaperView: View {
    let url: URL
    let mode: ScaleMode
    let playing: Bool

    var body: some View {
        if WallpaperMedia.kind(for: url) == .video {
            VideoWallpaperView(url: url, mode: mode, playing: playing)
        } else {
            GIFView(url: url, mode: mode, playing: playing)
        }
    }
}

struct VideoWallpaperView: NSViewRepresentable {
    let url: URL
    let mode: ScaleMode
    let playing: Bool

    func makeNSView(context: Context) -> LoopingVideoView { LoopingVideoView() }
    func updateNSView(_ view: LoopingVideoView, context: Context) {
        view.configure(url: url, mode: mode, playing: playing)
    }
    static func dismantleNSView(_ view: LoopingVideoView, coordinator: ()) { view.stop() }
}

final class LoopingVideoView: NSView {
    private(set) var source: URL?
    let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private let videoLayer = AVPlayerLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.masksToBounds = true
        player.isMuted = true
        player.volume = 0
        videoLayer.player = player
        layer?.addSublayer(videoLayer)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(url: URL, mode: ScaleMode, playing: Bool) {
        if source != url {
            stop()
            source = url
            videoLayer.player = player
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        }
        videoLayer.videoGravity = mode == .fill ? .resizeAspectFill : .resizeAspect
        if playing { player.play() } else { player.pause() }
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        videoLayer.frame = bounds
        CATransaction.commit()
    }

    func stop() {
        player.pause()
        looper?.disableLooping()
        looper = nil
        player.removeAllItems()
        videoLayer.player = nil
        source = nil
    }
}
