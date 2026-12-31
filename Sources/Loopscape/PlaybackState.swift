enum PlaybackState {
    case ready, playing, paused, sleeping, batteryPaused

    static func resolve(hasWallpaper: Bool, requested: Bool, sleeping: Bool,
                        pauseOnBattery: Bool, power: PowerSource) -> PlaybackState {
        guard hasWallpaper else { return .ready }
        guard requested else { return .paused }
        if sleeping { return .sleeping }
        if pauseOnBattery && power == .battery { return .batteryPaused }
        return .playing
    }

    var title: String {
        switch self {
        case .ready: return "Ready"
        case .playing: return "Playing"
        case .paused: return "Paused"
        case .sleeping: return "Sleeping"
        case .batteryPaused: return "On battery"
        }
    }

    var symbol: String {
        switch self {
        case .ready: return "photo"
        case .playing: return "play.circle.fill"
        case .paused: return "pause.circle.fill"
        case .sleeping: return "moon.zzz.fill"
        case .batteryPaused: return "battery.25percent"
        }
    }

    var detail: String {
        switch self {
        case .ready: return "Choose a GIF or video to get started."
        case .playing: return "Playing on all connected displays."
        case .paused: return "Your desktop is restored. Resume whenever you like."
        case .sleeping: return "Playback will resume after wake when your power settings allow it."
        case .batteryPaused: return "Paused on battery. Connect power or turn off Pause on battery power in Settings."
        }
    }
}
