enum PlaybackState {
    case ready, playing, paused, sleeping

    var title: String {
        switch self {
        case .ready: return "Ready"
        case .playing: return "Playing"
        case .paused: return "Paused"
        case .sleeping: return "Sleeping"
        }
    }

    var symbol: String {
        switch self {
        case .ready: return "photo"
        case .playing: return "play.circle.fill"
        case .paused: return "pause.circle.fill"
        case .sleeping: return "moon.zzz.fill"
        }
    }

    var detail: String {
        switch self {
        case .ready: return "Choose a GIF to get started."
        case .playing: return "Playing on all connected displays."
        case .paused: return "Your desktop is restored. Resume whenever you like."
        case .sleeping: return "Playback will resume when your Mac and displays wake."
        }
    }
}
