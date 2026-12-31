import XCTest
@testable import Loopscape

final class SleepStateTests: XCTestCase {
    func testWakingOneSourceDoesNotOverrideOtherSleepingSource() {
        for wakeSystemFirst in [false, true] {
            var state = SleepState()
            XCTAssertFalse(state.isSuspended)
            state.system = true
            state.displays = true
            XCTAssertTrue(state.isSuspended)
            if wakeSystemFirst { state.system = false } else { state.displays = false }
            XCTAssertTrue(state.isSuspended)
            state.system = false
            state.displays = false
            XCTAssertFalse(state.isSuspended)
        }
    }
}
