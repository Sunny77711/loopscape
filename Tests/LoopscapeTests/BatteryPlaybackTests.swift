import XCTest
import IOKit.ps
@testable import Loopscape

final class BatteryPlaybackTests: XCTestCase {
    func testPowerSourceMapping() {
        XCTAssertEqual(PowerSource(provider: kIOPSBatteryPowerValue), .battery)
        XCTAssertEqual(PowerSource(provider: kIOPSACPowerValue), .external)
        XCTAssertEqual(PowerSource(provider: nil), .unknown)
        XCTAssertEqual(PowerSource(provider: "unrecognized"), .unknown)
    }

    func testPlaybackPolicyAcrossAllInputCombinations() {
        for hasWallpaper in [false, true] {
            for requested in [false, true] {
                for sleeping in [false, true] {
                    for pauseOnBattery in [false, true] {
                        for power in [PowerSource.battery, .external, .unknown] {
                            let actual = PlaybackState.resolve(hasWallpaper: hasWallpaper, requested: requested,
                                                               sleeping: sleeping, pauseOnBattery: pauseOnBattery, power: power)
                            if !hasWallpaper { XCTAssertEqual(actual, .ready) }
                            else if !requested { XCTAssertEqual(actual, .paused) }
                            else if sleeping { XCTAssertEqual(actual, .sleeping) }
                            else if pauseOnBattery && power == .battery { XCTAssertEqual(actual, .batteryPaused) }
                            else { XCTAssertEqual(actual, .playing) }
                        }
                    }
                }
            }
        }
    }

    func testReconnectResumesOnlyWhenPlaybackWasRequested() {
        func state(_ power: PowerSource, requested: Bool = true) -> PlaybackState {
            PlaybackState.resolve(hasWallpaper: true, requested: requested, sleeping: false,
                                  pauseOnBattery: true, power: power)
        }
        XCTAssertEqual(state(.battery), .batteryPaused)
        XCTAssertEqual(state(.external), .playing)
        XCTAssertEqual(state(.battery, requested: false), .paused)
        XCTAssertEqual(state(.external, requested: false), .paused)
    }

    func testDisablingBatteryPreferenceAllowsPlaybackWithoutOverridingSleep() {
        XCTAssertEqual(PlaybackState.resolve(hasWallpaper: true, requested: true, sleeping: false,
                                            pauseOnBattery: false, power: .battery), .playing)
        XCTAssertEqual(PlaybackState.resolve(hasWallpaper: true, requested: true, sleeping: true,
                                            pauseOnBattery: false, power: .battery), .sleeping)
    }
}
