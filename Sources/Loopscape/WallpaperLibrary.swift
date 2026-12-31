import Foundation

struct SavedWallpaper: Codable, Identifiable, Equatable {
    let id: UUID
    let filename: String
    let displayName: String
    let importedAt: Date
    var kind: WallpaperMedia? { WallpaperMedia.kind(for: URL(fileURLWithPath: filename)) }
}

/// Owns only imported copies; the user's source files are never modified.
struct WallpaperLibrary {
    let directory: URL
    private var manifest: URL { directory.appendingPathComponent("library.json") }

    enum LibraryError: LocalizedError {
        case invalidFilename
        var errorDescription: String? { "The library contains an invalid stored filename." }
    }

    private func validate(_ items: [SavedWallpaper]) throws {
        for item in items {
            guard !item.filename.isEmpty, item.filename != ".", item.filename != "..",
                  !item.filename.contains("/"), !item.filename.contains("\\"),
                  !item.filename.contains("\0"), item.kind != nil else {
                throw LibraryError.invalidFilename
            }
        }
    }

    func load() throws -> [SavedWallpaper] {
        guard FileManager.default.fileExists(atPath: manifest.path) else { return [] }
        let items = try JSONDecoder().decode([SavedWallpaper].self, from: Data(contentsOf: manifest))
        try validate(items)
        return items
    }

    func url(for item: SavedWallpaper) -> URL {
        directory.appendingPathComponent(item.filename)
    }

    func save(_ items: [SavedWallpaper]) throws {
        try validate(items)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(items).write(to: manifest, options: .atomic)
    }

    func adding(_ source: URL, to items: [SavedWallpaper]) throws -> [SavedWallpaper] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard WallpaperMedia.kind(for: source) != nil else { throw WallpaperMedia.ImportError.unsupported }
        let id = UUID()
        let item = SavedWallpaper(id: id, filename: id.uuidString + "." + source.pathExtension.lowercased(),
                                  displayName: source.lastPathComponent, importedAt: Date())
        try FileManager.default.copyItem(at: source, to: url(for: item))
        do {
            let updated = [item] + items
            try save(updated)
            return updated
        } catch {
            try? FileManager.default.removeItem(at: url(for: item))
            throw error
        }
    }

    func deleting(_ item: SavedWallpaper, from items: [SavedWallpaper]) throws -> [SavedWallpaper] {
        let updated = items.filter { $0.id != item.id }
        // Persist first: a failed manifest write must not erase a library entry's file.
        try save(updated)
        try? FileManager.default.removeItem(at: url(for: item))
        return updated
    }
}
