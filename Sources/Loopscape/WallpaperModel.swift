import AppKit
import SwiftUI
import ImageIO
import UniformTypeIdentifiers

enum ScaleMode: String { case fill, fit }

@MainActor
final class WallpaperModel: ObservableObject {
    @Published private(set) var wallpapers: [SavedWallpaper] = []
    private var libraryLoaded = true
    private var library: WallpaperLibrary { WallpaperLibrary(directory: storage) }
    @Published private(set) var mediaURL: URL?
    @Published private(set) var mediaDisplayName: String?
    @Published private(set) var isRunning = false
    @Published var error: String?
    @Published private(set) var isImporting = false
    @Published private(set) var powerSource: PowerSource = .unknown
    @Published var pauseOnBattery = false {
        didSet {
            guard oldValue != pauseOnBattery else { return }
            UserDefaults.standard.set(pauseOnBattery, forKey: "pauseOnBattery")
            refreshWindows()
        }
    }
    private var powerMonitor: PowerSourceMonitor?
    @Published var mode: ScaleMode = .fill {
        didSet {
            guard oldValue != mode else { return }
            UserDefaults.standard.set(mode.rawValue, forKey: "scaleMode")
            refreshWindows()
        }
    }
    var playbackState: PlaybackState {
        PlaybackState.resolve(hasWallpaper: mediaURL != nil, requested: isRunning,
                              sleeping: suspended, pauseOnBattery: pauseOnBattery, power: powerSource)
    }
    var status: String { playbackState.detail }
    var isPlaying: Bool { playbackState == .playing }
    private var windows: [NSWindow] = []
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    @Published private(set) var suspended = false
    private var sleepState = SleepState()
    private let storage = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Loopscape", isDirectory: true)

    init() {
        pauseOnBattery = UserDefaults.standard.bool(forKey: "pauseOnBattery")
        mode = ScaleMode(rawValue: UserDefaults.standard.string(forKey: "scaleMode") ?? "fill") ?? .fill
        if let name = UserDefaults.standard.string(forKey: "gifName") {
            let url = storage.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: url.path) {
                mediaURL = url
                mediaDisplayName = UserDefaults.standard.string(forKey: "gifDisplayName") ?? name
            }
        }
        do {
            wallpapers = try library.load()
            // Adopt the existing saved GIF without moving or deleting its copy.
            if let url = mediaURL, !wallpapers.contains(where: { $0.filename == url.lastPathComponent }) {
                let item = SavedWallpaper(id: UUID(), filename: url.lastPathComponent,
                                          displayName: mediaDisplayName ?? url.lastPathComponent, importedAt: Date())
                let updated = [item] + wallpapers
                try library.save(updated)
                wallpapers = updated
            }
        } catch {
            libraryLoaded = false
            self.error = "Couldn’t load the wallpaper library: " + error.localizedDescription
        }
        powerMonitor = PowerSourceMonitor { [weak self] power in
            guard let self, self.powerSource != power else { return }
            self.powerSource = power
            self.refreshWindows()
        }
        let center = NSWorkspace.shared.notificationCenter
        observers.append((center, center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.suspend(true, system: true) }
        }))
        observers.append((center, center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.suspend(false, system: true) }
        }))
        observers.append((center, center.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.suspend(true, system: false) }
        }))
        observers.append((center, center.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.suspend(false, system: false) }
        }))
        observers.append((NotificationCenter.default, NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshWindows() }
        }))
    }

    deinit {
        for (center, token) in observers { center.removeObserver(token) }
    }

    func chooseMedia() {
        guard !isImporting else { return }
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.gif, .mpeg4Movie, .quickTimeMovie, UTType(filenameExtension: "m4v") ?? .movie]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            Task { await importMedia(url) }
        }
    }

    func importMedia(_ url: URL) async {
        guard !isImporting else { return }
        isImporting = true
        error = nil
        defer { isImporting = false }
        do {
            try await WallpaperMedia.validate(url)
            try Task.checkCancellation()
            guard libraryLoaded else {
                error = "The library could not be loaded. Restart the app before importing more wallpapers."
                return
            }
            wallpapers = try library.adding(url, to: wallpapers)
            if let item = wallpapers.first { select(item) }
        } catch is CancellationError {
            // Closing a cancelled import is not a media failure.
        } catch { self.error = error.localizedDescription }
    }

    func togglePlayback() {
        guard mediaURL != nil else { return }
        isRunning.toggle()
        refreshWindows()
    }

    func remove() {
        isRunning = false
        mediaURL = nil
        mediaDisplayName = nil
        UserDefaults.standard.removeObject(forKey: "gifDisplayName")
        UserDefaults.standard.removeObject(forKey: "gifName")
        refreshWindows()
    }

    func savedURL(for item: SavedWallpaper) -> URL { library.url(for: item) }

    func isSelected(_ item: SavedWallpaper) -> Bool {
        mediaURL == library.url(for: item)
    }

    func select(_ item: SavedWallpaper) {
        let url = library.url(for: item)
        guard FileManager.default.fileExists(atPath: url.path) else {
            error = "This saved wallpaper is missing. Delete its library entry and import it again."
            return
        }
        mediaURL = url
        mediaDisplayName = item.displayName
        UserDefaults.standard.set(item.filename, forKey: "gifName")
        UserDefaults.standard.set(item.displayName, forKey: "gifDisplayName")
        isRunning = true
        refreshWindows()
    }

    func delete(_ item: SavedWallpaper) {
        do {
            let updated = try library.deleting(item, from: wallpapers)
            if isSelected(item) { remove() }
            wallpapers = updated
        } catch { self.error = error.localizedDescription }
    }

    private func suspend(_ value: Bool, system: Bool) {
        if system { sleepState.system = value } else { sleepState.displays = value }
        let updated = sleepState.isSuspended
        guard suspended != updated else { return }
        suspended = updated
        if !updated { powerMonitor?.refresh() }
        refreshWindows()
    }

    private func refreshWindows() {
        windows.forEach { $0.close() }
        windows.removeAll()
        guard isPlaying, let url = mediaURL else { return }
        for screen in NSScreen.screens {
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.ignoresMouseEvents = true
            window.hasShadow = false
            window.backgroundColor = .black
            window.contentView = NSHostingView(rootView: WallpaperView(url: url, mode: mode, playing: true))
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            windows.append(window)
        }
    }
}
