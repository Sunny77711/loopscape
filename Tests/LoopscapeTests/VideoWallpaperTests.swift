import XCTest
import AVFoundation
import CoreVideo
@testable import Loopscape

final class VideoWallpaperTests: XCTestCase {
    private func withDirectory(_ body: (URL) async throws -> Void) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try await body(root)
    }

    // A silent, two-frame test clip generated locally; no external media needed.
    private func makeVideo(at url: URL) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: 32, AVVideoHeightKey: 32
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input,
            sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB])
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        var buffer: CVPixelBuffer?
        XCTAssertEqual(CVPixelBufferCreate(nil, 32, 32, kCVPixelFormatType_32ARGB, nil, &buffer), kCVReturnSuccess)
        let pixelBuffer = try XCTUnwrap(buffer)
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        CVPixelBufferGetBaseAddress(pixelBuffer)?.initializeMemory(as: UInt8.self, repeating: 128,
                                                                 count: CVPixelBufferGetDataSize(pixelBuffer))
        CVPixelBufferUnlockBaseAddress(pixelBuffer, [])
        for index in 0..<2 {
            let deadline = Date().addingTimeInterval(10)
            while !input.isReadyForMoreMediaData {
                guard Date() < deadline, writer.status == .writing else {
                    writer.cancelWriting()
                    throw NSError(domain: "VideoFixtureTimeout", code: 1)
                }
                try await Task.sleep(nanoseconds: 1_000_000)
            }
            XCTAssertTrue(adaptor.append(pixelBuffer, withPresentationTime: CMTime(value: Int64(index), timescale: 2)))
        }
        writer.endSession(atSourceTime: CMTime(value: 1, timescale: 1))
        input.markAsFinished()
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed, writer.error?.localizedDescription ?? "")
    }

    func testGeneratedVideoValidatesAndSurvivesLibraryReload() async throws {
        try await withDirectory { root in
            let source = root.appendingPathComponent("My loop.MOV")
            try await self.makeVideo(at: source)
            try await WallpaperMedia.validate(source)
            let library = WallpaperLibrary(directory: root.appendingPathComponent("library"))
            let items = try library.adding(source, to: [])
            XCTAssertEqual(items[0].kind, .video)
            XCTAssertTrue(items[0].filename.hasSuffix(".mov"))
            XCTAssertEqual(items[0].displayName, "My loop.MOV")
            XCTAssertEqual(try library.load(), items)
            try await WallpaperMedia.validate(library.url(for: items[0]))
        }
    }

    func testCorruptVideoIsRejected() async throws {
        try await withDirectory { root in
            let url = root.appendingPathComponent("broken.mp4")
            try Data("not video".utf8).write(to: url)
            do { try await WallpaperMedia.validate(url); XCTFail("Corrupt video accepted") }
            catch { /* Expected: decoding or asset validation fails. */ }
        }
    }

    func testRemoteAndUnsupportedMediaAreRejected() async {
        for url in [URL(string: "https://example.com/clip.mp4")!, URL(fileURLWithPath: "/tmp/audio.mp3")] {
            do { try await WallpaperMedia.validate(url); XCTFail("Unsupported media accepted") }
            catch { XCTAssertTrue(error is WallpaperMedia.ImportError) }
        }
    }

    func testLegacyGIFEntryDecodesWithoutNewFields() throws {
        let id = UUID()
        let json = """
        [{"id":"\(id)","filename":"old.gif","displayName":"Original.gif","importedAt":0}]
        """
        let entries = try JSONDecoder().decode([SavedWallpaper].self, from: Data(json.utf8))
        XCTAssertEqual(entries[0].kind, .gif)
        XCTAssertEqual(entries[0].displayName, "Original.gif")
    }

    func testSupportedFormats() {
        for ext in ["mp4", "MOV", "m4v"] {
            XCTAssertEqual(WallpaperMedia.kind(for: URL(fileURLWithPath: "clip." + ext)), .video)
        }
        XCTAssertEqual(WallpaperMedia.kind(for: URL(fileURLWithPath: "loop.GIF")), .gif)
        XCTAssertNil(WallpaperMedia.kind(for: URL(fileURLWithPath: "audio.mp3")))
    }

    @MainActor func testPlayerIsMutedAndReleasesItemsOnStop() async throws {
        try await withDirectory { root in
            let url = root.appendingPathComponent("loop.mov")
            try await self.makeVideo(at: url)
            let view = await MainActor.run {
                let view = LoopingVideoView()
                view.configure(url: url, mode: .fit, playing: false)
                return view
            }
            // AVPlayerLooper prepares its queue asynchronously.
            let deadline = Date().addingTimeInterval(5)
            while await MainActor.run(body: { view.player.items().isEmpty }), Date() < deadline {
                try await Task.sleep(nanoseconds: 10_000_000)
            }
            await MainActor.run {
                XCTAssertTrue(view.player.isMuted)
                XCTAssertEqual(view.player.volume, 0)
                XCTAssertEqual(view.player.rate, 0)
                XCTAssertFalse(view.player.items().isEmpty)
                view.stop()
                XCTAssertTrue(view.player.items().isEmpty)
                XCTAssertNil(view.source)
            }
        }
    }
}
