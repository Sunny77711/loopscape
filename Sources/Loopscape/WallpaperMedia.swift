import Foundation
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

enum WallpaperMedia: Equatable {
    case gif, video

    static func kind(for url: URL) -> WallpaperMedia? {
        switch url.pathExtension.lowercased() {
        case "gif": return .gif
        case "mp4", "mov", "m4v": return .video
        default: return nil
        }
    }

    enum ImportError: LocalizedError {
        case unsupported, invalidGIF, invalidVideo
        var errorDescription: String? {
            switch self {
            case .unsupported: return "Choose a local animated GIF, MP4, MOV, or M4V video."
            case .invalidGIF: return "Choose an animated GIF with at least two frames."
            case .invalidVideo: return "Choose a playable, unprotected video with a video track and a finite duration."
            }
        }
    }

    static func validate(_ url: URL) async throws {
        guard url.isFileURL, let kind = kind(for: url) else { throw ImportError.unsupported }
        switch kind {
        case .gif:
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  CGImageSourceGetType(source) as String? == UTType.gif.identifier,
                  CGImageSourceGetCount(source) > 1 else { throw ImportError.invalidGIF }
        case .video:
            let asset = AVURLAsset(url: url)
            let playable = try await asset.load(.isPlayable)
            let protected = try await asset.load(.hasProtectedContent)
            let duration = try await asset.load(.duration)
            let tracks = try await asset.loadTracks(withMediaType: .video)
            guard playable, !protected, !tracks.isEmpty,
                  duration.seconds.isFinite, duration.seconds > 0 else { throw ImportError.invalidVideo }
            // Verify that macOS can decode a frame before saving the file.
            let generator = AVAssetImageGenerator(asset: asset)
            generator.maximumSize = CGSize(width: 320, height: 180)
            _ = try await generator.image(at: .zero)
        }
    }
}
