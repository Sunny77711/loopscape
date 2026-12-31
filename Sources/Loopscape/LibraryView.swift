import SwiftUI
import ImageIO
import AVFoundation

struct LibraryView: View {
    @ObservedObject var model: WallpaperModel
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var pendingDelete: SavedWallpaper?

    private var filtered: [SavedWallpaper] {
        model.wallpapers.filter { $0.matches(search: search) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your loops").font(.title.bold())
                    Text("\(model.wallpapers.count) saved • Select a wallpaper to play it")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if let error = model.error {
                Text(error).font(.callout).foregroundStyle(.red)
            }
            HStack {
                TextField("Search filenames", text: $search).textFieldStyle(.roundedBorder)
                if !search.isEmpty {
                    Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Clear filename search")
                        .help("Show all saved wallpapers")
                }
            }
            if filtered.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "square.grid.2x2").font(.largeTitle).foregroundStyle(.teal)
                    Text(search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Your library starts with a wallpaper" : "No matching wallpapers")
                        .font(.headline)
                    Text(search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Import GIFs or videos from the main window. They’ll stay here for next time." : "Try another filename.")
                        .foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 16)], spacing: 16) {
                        ForEach(filtered) { item in
                            VStack(alignment: .leading, spacing: 10) {
                                Button {
                                    model.select(item)
                                } label: {
                                    LibraryThumbnail(url: model.savedURL(for: item))
                                        .overlay(alignment: .bottomLeading) {
                                            Text(item.kind == .video ? "VIDEO" : "GIF")
                                                .font(.caption2.bold()).padding(5)
                                                .background(.regularMaterial, in: Capsule()).padding(6)
                                        }
                                        .overlay(alignment: .topTrailing) {
                                            if model.isSelected(item) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundStyle(.white, .teal)
                                                    .padding(8)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Play \(item.displayName)")
                                .accessibilityValue(model.isSelected(item) ? "Selected" : "Not selected")
                                .help("Play \(item.displayName)")
                                HStack {
                                    Text(item.displayName).font(.caption.weight(.medium))
                                        .lineLimit(1).truncationMode(.middle).help(item.displayName)
                                    Spacer(minLength: 0)
                                    Button { pendingDelete = item } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel("Delete \(item.displayName)")
                                }
                            }
                            .padding(10)
                            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 14))
                        }
                    }
                }
            }
        }
        .padding(24)
        .frame(minWidth: 600, idealWidth: 680, minHeight: 440, idealHeight: 520)
        .alert("Delete saved wallpaper?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
        ), presenting: pendingDelete) { item in
            Button("Delete", role: .destructive) { model.delete(item); pendingDelete = nil }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: { item in
            Text("Delete \(item.displayName) from Loopscape? Your original file stays untouched.")
        }
    }
}

private struct LibraryThumbnail: View {
    let url: URL
    @State private var thumbnail: CGImage?

    var body: some View {
        ZStack {
            Color.black.opacity(0.15)
            if let thumbnail {
                Image(decorative: thumbnail, scale: 1)
                    .resizable().scaledToFit()
            } else {
                Image(systemName: "photo").foregroundStyle(.secondary)
            }
        }
        .frame(height: 100)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .task(id: url) {
            thumbnail = nil
            if WallpaperMedia.kind(for: url) == .video {
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 320, height: 200)
                defer { generator.cancelAllCGImageGeneration() }
                if let result = try? await generator.image(at: .zero), !Task.isCancelled {
                    thumbnail = result.image
                }
            } else {
                // Library tiles never animate or play audio.
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return }
                thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 320,
                    kCGImageSourceCreateThumbnailWithTransform: true
                ] as CFDictionary)
            }
        }
    }
}
