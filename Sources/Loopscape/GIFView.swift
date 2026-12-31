import AppKit
import SwiftUI

// NSImageView uses the GIF's embedded frame durations and animation loop.
struct GIFView: NSViewRepresentable {
    let url: URL
    let mode: ScaleMode
    let playing: Bool

    func makeNSView(context: Context) -> AnimatedImageView {
        let view = AnimatedImageView()
        view.imageAlignment = .alignCenter
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.black.cgColor
        view.layer?.masksToBounds = true
        return view
    }

    static func dismantleNSView(_ view: AnimatedImageView, coordinator: ()) {
        view.animates = false
        view.image = nil
        view.source = nil
    }

    func updateNSView(_ view: AnimatedImageView, context: Context) {
        if view.source != url {
            view.source = url
            view.image = NSImage(contentsOf: url)
        }
        view.fill = mode == .fill
        view.animates = playing
        view.needsLayout = true
    }
}

final class AnimatedImageView: NSView {
    var source: URL?
    var fill = true
    private let imageView = NSImageView()
    var image: NSImage? {
        get { imageView.image }
        set { imageView.image = newValue }
    }
    var animates: Bool {
        get { imageView.animates }
        set { imageView.animates = newValue }
    }
    var imageAlignment: NSImageAlignment {
        get { imageView.imageAlignment }
        set { imageView.imageAlignment = newValue }
    }
    override init(frame: NSRect) {
        super.init(frame: frame)
        imageView.imageScaling = .scaleAxesIndependently
        addSubview(imageView)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layout() {
        super.layout()
        guard let size = image?.size, size.width > 0, size.height > 0 else { return }
        let factor = fill ? max(bounds.width / size.width, bounds.height / size.height)
                          : min(bounds.width / size.width, bounds.height / size.height)
        let scaled = NSSize(width: size.width * factor, height: size.height * factor)
        imageView.frame = NSRect(x: (bounds.width - scaled.width) / 2,
                                 y: (bounds.height - scaled.height) / 2,
                                 width: scaled.width, height: scaled.height)
    }
}
