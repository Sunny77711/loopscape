import AppKit
import SwiftUI
import ImageIO
import UniformTypeIdentifiers

enum ScaleMode: String { case fill, fit }

@MainActor
final class WallpaperModel: ObservableObject {
    @Published private(set) var gifURL: URL?
    @Published private(set) var gifDisplayName: String?
    @Published private(set) var isRunning = false
    @Published var error: String?
    @Published var mode: ScaleMode = .fill {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "scaleMode")
            refreshWindows()
        }
    }
    var playbackState: PlaybackState {
        guard gifURL != nil else { return .ready }
        guard isRunning else { return .paused }
        return suspended ? .sleeping : .playing
    }
    var status: String { playbackState.detail }
    var isPlaying: Bool { playbackState == .playing }
    private var windows: [NSWindow] = []
    private var observers: [NSObjectProtocol] = []
    @Published private(set) var suspended = false
    private let storage = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Loopscape", isDirectory: true)

    init() {
        mode = ScaleMode(rawValue: UserDefaults.standard.string(forKey: "scaleMode") ?? "fill") ?? .fill
        if let name = UserDefaults.standard.string(forKey: "gifName") {
            let url = storage.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: url.path) {
                gifURL = url
                gifDisplayName = UserDefaults.standard.string(forKey: "gifDisplayName") ?? name
            }
        }
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.suspend(true) }
        })
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.suspend(false) }
        })
        observers.append(center.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.suspend(true) }
        })
        observers.append(center.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.suspend(false) }
        })
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshWindows() }
        })
    }

    func chooseGIF() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.gif]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url { importGIF(url) }
    }

    func importGIF(_ url: URL) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              CGImageSourceGetType(source) as String? == UTType.gif.identifier,
              CGImageSourceGetCount(source) > 1 else {
            error = "Choose an animated GIF with at least two frames."
            return
        }
        do {
            try FileManager.default.createDirectory(at: storage, withIntermediateDirectories: true)
            let destination = storage.appendingPathComponent(UUID().uuidString + ".gif")
            try FileManager.default.copyItem(at: url, to: destination)
            let previous = gifURL
            gifURL = destination
            gifDisplayName = url.lastPathComponent
            UserDefaults.standard.set(gifDisplayName, forKey: "gifDisplayName")
            UserDefaults.standard.set(destination.lastPathComponent, forKey: "gifName")
            isRunning = true
            refreshWindows()
            if let previous, previous.deletingLastPathComponent() == storage {
                try? FileManager.default.removeItem(at: previous)
            }
        } catch { self.error = error.localizedDescription }
    }

    func togglePlayback() {
        guard gifURL != nil else { return }
        isRunning.toggle()
        refreshWindows()
    }

    func remove() {
        let previous = gifURL
        isRunning = false
        gifURL = nil
        gifDisplayName = nil
        UserDefaults.standard.removeObject(forKey: "gifDisplayName")
        UserDefaults.standard.removeObject(forKey: "gifName")
        refreshWindows()
        if let previous { try? FileManager.default.removeItem(at: previous) }
    }

    private func suspend(_ value: Bool) {
        suspended = value
        refreshWindows()
    }

    private func refreshWindows() {
        windows.forEach { $0.close() }
        windows.removeAll()
        guard isRunning, !suspended, let url = gifURL else { return }
        for screen in NSScreen.screens {
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.ignoresMouseEvents = true
            window.hasShadow = false
            window.backgroundColor = .black
            window.contentView = NSHostingView(rootView: GIFView(url: url, mode: mode, playing: true))
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            windows.append(window)
        }
    }
}
