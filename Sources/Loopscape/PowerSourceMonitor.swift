import Foundation
import IOKit.ps

enum PowerSource: Equatable {
    case battery, external, unknown

    init(provider: String?) {
        switch provider {
        case kIOPSBatteryPowerValue: self = .battery
        case kIOPSACPowerValue: self = .external
        default: self = .unknown
        }
    }
}

/// Watches power changes on the main run loop without polling.
@MainActor
final class PowerSourceMonitor {
    private var source: CFRunLoopSource?
    private let onChange: (PowerSource) -> Void

    init(onChange: @escaping (PowerSource) -> Void) {
        self.onChange = onChange
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<PowerSourceMonitor>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor [weak monitor] in monitor?.refresh() }
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
        refresh()
    }

    func refresh() {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let provider = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else {
            onChange(.unknown)
            return
        }
        onChange(PowerSource(provider: provider as String))
    }

    deinit {
        if let source { CFRunLoopSourceInvalidate(source) }
    }
}
