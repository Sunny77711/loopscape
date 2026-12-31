import XCTest
import AppKit
@testable import Loopscape

final class GIFViewTests: XCTestCase {
    @MainActor func testTeardownStopsAnimationAndReleasesImage() {
        let view = AnimatedImageView()
        view.source = URL(fileURLWithPath: "/tmp/loop.gif")
        view.image = NSImage(size: NSSize(width: 32, height: 32))
        view.animates = true
        GIFView.dismantleNSView(view, coordinator: ())
        XCTAssertFalse(view.animates)
        XCTAssertNil(view.image)
        XCTAssertNil(view.source)
    }
}
