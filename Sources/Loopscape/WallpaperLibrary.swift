import Foundation

struct SavedWallpaper: Codable, Identifiable, Equatable {
    let id: UUID
    let filename: String
    let displayName: String
    let importedAt: Date
    var kind: WallpaperMedia? { WallpaperMedia.kind(for: URL(fileURLWithPath: filename)) }

    func matches(search: String) -> Bool {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty || displayName.range(of: query, options: [.caseInsensitive, .diacriticInsensitive],
                                                  locale: .current) != nil
    }
}

/// Owns only imported copies; the user's source files are never modified.
struct WallpaperLibrary {
    let directory: URL
    private var manifest: URL { directory.appendingPathComponent("library.json") }

    enum LibraryError: LocalizedError {
        case invalidFilename, duplicateEntry
        var errorDescription: String? {
            switch self {
            case .invalidFilename: return "The library contains an invalid stored filename."
            case .duplicateEntry: return "The library contains duplicate wallpaper entries."
            }
        }
    }

    private func validate(_ items: [SavedWallpaper]) throws {
        guard Set(items.map(\.id)).count == items.count,
              Set(items.map { $0.filename.lowercased() }).count == items.count else {
            throw LibraryError.duplicateEntry
        }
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
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(items).write(to: manifest, options: .atomic)
    }

    func adding(_ source: URL, to items: [SavedWallpaper]) throws -> [SavedWallpaper] {
        guard source.isFileURL, WallpaperMedia.kind(for: source) != nil else {
            throw WallpaperMedia.ImportError.unsupported
        }
        guard try source.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw WallpaperMedia.ImportError.unsupported
        }
        try validate(items)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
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
        try validate(items)
        guard let stored = items.first(where: { $0.id == item.id }) else { return items }
        let updated = items.filter { $0.id != stored.id }
        // Persist first: a failed manifest write must not erase a library entry's file.
        try save(updated)
        try? FileManager.default.removeItem(at: url(for: stored))
        return updated
    }
}
