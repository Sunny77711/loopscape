import SwiftUI
import AppKit

@main
struct LoopscapeApp: App {
    @StateObject private var model = WallpaperModel()

    var body: some Scene {
        WindowGroup("Loopscape") {
            ContentView(model: model)
                .frame(minWidth: 640, minHeight: 480)
        }
        .defaultSize(width: 760, height: 580)

        MenuBarExtra("Loopscape", systemImage: "photo.on.rectangle.angled") {
            Button("Choose GIF…") { model.chooseGIF() }
            Button(model.isRunning ? "Pause Wallpaper" : "Resume Wallpaper") { model.togglePlayback() }
                .disabled(model.gifURL == nil)
            Button("Remove Wallpaper") { model.remove() }
            Divider()
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
    }
}

struct ContentView: View {
    @ObservedObject var model: WallpaperModel

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("A little life for your desktop.").font(.largeTitle.bold())
                    Text("Your favorite GIF, quietly looping behind your icons.").foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "sparkles").font(.largeTitle).foregroundStyle(.mint)
            }
            ZStack {
                RoundedRectangle(cornerRadius: 18).fill(.black.opacity(0.25))
                if let url = model.gifURL {
                    GIFView(url: url, mode: model.mode, playing: model.isRunning)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "photo.badge.plus").font(.system(size: 44)).foregroundStyle(.mint)
                        Text("Give your desktop something to loop").font(.title3.bold())
                        Text("Choose a GIF or drop one here").foregroundStyle(.secondary)
                        Button("Choose GIF…", action: model.chooseGIF).buttonStyle(.borderedProminent).tint(.mint)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                guard let provider = providers.first else { return false }
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in model.importGIF(url) }
                }
                return true
            }
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.gifDisplayName ?? "No GIF selected").font(.headline).lineLimit(1)
                        .truncationMode(.middle)
                        .help(model.gifDisplayName ?? "No GIF selected")
                    Text(model.status).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Scale", selection: $model.mode) {
                    Text("Fill").tag(ScaleMode.fill)
                    Text("Fit").tag(ScaleMode.fit)
                }.pickerStyle(.segmented).frame(width: 130)
                Button("Choose…", action: model.chooseGIF)
                Button(model.isRunning ? "Pause" : "Set Wallpaper", action: model.togglePlayback)
                    .buttonStyle(.borderedProminent).tint(.mint).disabled(model.gifURL == nil)
            }
            Text("Runs on all connected displays • Pauses while your Mac sleeps • Quit to restore your desktop")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(28)
        .alert("Couldn’t open GIF", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("OK") { model.error = nil }
        } message: { Text(model.error ?? "") }
    }
}
