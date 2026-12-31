import SwiftUI
import AppKit

@main
struct LoopscapeApp: App {
    @StateObject private var model = WallpaperModel()
    @StateObject private var loginItem = LoginItemModel()

    var body: some Scene {
        WindowGroup("Loopscape") {
            ContentView(model: model)
                .frame(minWidth: 640, minHeight: 680)
        }
        .defaultSize(width: 780, height: 720)

        Settings {
            SettingsView(loginItem: loginItem, wallpaper: model)
        }

        MenuBarExtra("Loopscape", systemImage: "photo.on.rectangle.angled") {
            Label(model.playbackState.title, systemImage: model.playbackState.symbol)
            Divider()
            Button("Choose Wallpaper…") { model.chooseMedia() }
                .disabled(model.isImporting)
            Button(model.isRunning ? "Pause Wallpaper" : "Resume Wallpaper") { model.togglePlayback() }
                .disabled(model.mediaURL == nil)
            Button("Clear Wallpaper") { model.remove() }
                .disabled(model.mediaURL == nil)
            Divider()
            if #available(macOS 14.0, *) {
                SettingsLink { Text("Settings…") }
                    .keyboardShortcut(",", modifiers: .command)
            } else {
                Button("Settings…") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
    }
}

struct ContentView: View {
    @ObservedObject var model: WallpaperModel
    @State private var isDropTargeted = false
    @State private var showingLibrary = false

    private var statusColor: Color {
        switch model.playbackState {
        case .ready: return .secondary
        case .playing: return .teal
        case .paused: return .orange
        case .sleeping: return .indigo
        case .batteryPaused: return .orange
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 14) {
                Image(systemName: "infinity")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(
                        LinearGradient(colors: [.mint, .teal], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 17)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Loopscape")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Text("A little life for your desktop.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { showingLibrary = true } label: {
                    Label("Library", systemImage: "square.grid.2x2")
                }
                .help("Browse saved wallpapers")
                Label(model.playbackState.title, systemImage: model.playbackState.symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(statusColor.opacity(0.12), in: Capsule())
                    .accessibilityLabel("Wallpaper status: \(model.playbackState.title)")
            }
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(.background.opacity(0.7))
                if let url = model.mediaURL {
                    WallpaperView(url: url, mode: model.mode, playing: model.isPlaying)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                } else {
                    VStack(spacing: 14) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 36, weight: .light))
                            .foregroundStyle(.teal)
                            .frame(width: 76, height: 76)
                            .background(.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 22))
                            .accessibilityHidden(true)
                        VStack(spacing: 6) {
                            Text("Your desktop, in motion")
                                .font(.title2.weight(.semibold))
                            Text("Drop a GIF or video here to make it yours.")
                                .foregroundStyle(.secondary)
                        }
                        Button("Choose Wallpaper…", action: model.chooseMedia)
                            .buttonStyle(.borderedProminent)
                            .disabled(model.isImporting)
                            .tint(.teal)
                            .controlSize(.large)
                    }
                    .padding(24)
                }
                if isDropTargeted {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(.teal.opacity(0.18))
                        .overlay {
                            Label("Drop your wallpaper to play", systemImage: "arrow.down.doc")
                                .font(.headline)
                                .padding(16)
                                .background(.regularMaterial, in: Capsule())
                        }
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 220, maxHeight: .infinity)
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(isDropTargeted ? Color.teal : Color.primary.opacity(0.1),
                                  style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1,
                                                     dash: model.mediaURL == nil ? [7, 5] : []))
                    .allowsHitTesting(false)
            }
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                guard !model.isImporting, let provider = providers.first else { return false }
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in await model.importMedia(url) }
                }
                return true
            }
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "photo")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(model.mediaDisplayName ?? "No wallpaper selected")
                            .font(.headline)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(model.mediaDisplayName ?? "No wallpaper selected")
                        if model.isImporting {
                            ProgressView().controlSize(.small)
                                .accessibilityLabel("Importing wallpaper")
                        }
                        Text(model.isImporting ? "Checking and importing wallpaper…" : model.status)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                Divider()
                HStack(spacing: 10) {
                    Picker("Scale", selection: $model.mode) {
                        Text("Fill").tag(ScaleMode.fill)
                        Text("Fit").tag(ScaleMode.fit)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 120)
                    .disabled(model.mediaURL == nil)
                    .help("Fill crops to cover the screen. Fit shows the whole wallpaper with black borders.")
                    Spacer(minLength: 0)
                    Button(action: model.chooseMedia) {
                        Label("Choose…", systemImage: "folder")
                    }
                    .keyboardShortcut("o", modifiers: .command)
                    .help("Import a GIF or video (⌘O)")
                    .disabled(model.isImporting)
                    Button(action: model.remove) {
                        Label("Clear", systemImage: "xmark.circle")
                    }
                    .disabled(model.mediaURL == nil)
                    .help("Restore your desktop. Your wallpaper stays in the library.")
                    Button(action: model.togglePlayback) {
                        Label(model.isRunning ? "Pause" : "Resume", systemImage: model.isRunning ? "pause.fill" : "play.fill")
                            .frame(minWidth: 76)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                    .disabled(model.mediaURL == nil)
                    .help(model.isRunning ? "Pause playback and restore your desktop." : "Play your wallpaper on all connected displays.")
                }
                .controlSize(.large)
            }
            .padding(16)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            Label("Sleep pauses playback automatically. Quit restores your desktop.", systemImage: "moon")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(28)
        .background {
            LinearGradient(
                colors: [Color(nsColor: .windowBackgroundColor), Color.mint.opacity(0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showingLibrary) { LibraryView(model: model) }
        .alert("Loopscape needs your attention", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("OK") { model.error = nil }
        } message: { Text(model.error ?? "") }
    }
}
