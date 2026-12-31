import XCTest
@testable import Loopscape

final class WallpaperLibraryTests: XCTestCase {
    private func withLibrary(_ body: (WallpaperLibrary, URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("My favorite loop.gif")
        try Data("fixture".utf8).write(to: source)
        try body(WallpaperLibrary(directory: root.appendingPathComponent("library")), source)
    }

    func testImportsKeepNamesAndUseUniqueCopiesAcrossReloads() throws {
        try withLibrary { library, source in
            XCTAssertEqual(try library.load(), [])
            let first = try library.adding(source, to: [])
            let second = try library.adding(source, to: first)
            XCTAssertEqual(second.count, 2)
            XCTAssertNotEqual(second[0].filename, second[1].filename)
            XCTAssertEqual(second[0].displayName, source.lastPathComponent)
            XCTAssertEqual(try library.load(), second)
            XCTAssertEqual(try Data(contentsOf: library.url(for: second[0])), try Data(contentsOf: source))
        }
    }

    func testDeletionPreservesOtherWallpapersAndOriginal() throws {
        try withLibrary { library, source in
            let items = try library.adding(source, to: library.adding(source, to: []))
            let kept = try library.deleting(items[0], from: items)
            XCTAssertEqual(try library.load(), kept)
            XCTAssertEqual(kept, [items[1]])
            XCTAssertFalse(FileManager.default.fileExists(atPath: library.url(for: items[0]).path))
            XCTAssertTrue(FileManager.default.fileExists(atPath: library.url(for: items[1]).path))
            XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
        }
    }

    func testFailedManifestWriteRollsBackImportedCopy() throws {
        try withLibrary { library, source in
            try FileManager.default.createDirectory(at: library.directory.appendingPathComponent("library.json"), withIntermediateDirectories: true)
            XCTAssertThrowsError(try library.adding(source, to: []))
            let files = try FileManager.default.contentsOfDirectory(atPath: library.directory.path)
            XCTAssertEqual(files, ["library.json"])
        }
    }

    func testCorruptManifestIsReportedWithoutOverwriting() throws {
        try withLibrary { library, _ in
            try FileManager.default.createDirectory(at: library.directory, withIntermediateDirectories: true)
            let url = library.directory.appendingPathComponent("library.json")
            let data = Data("broken json".utf8)
            try data.write(to: url)
            XCTAssertThrowsError(try library.load())
            XCTAssertEqual(try Data(contentsOf: url), data)
        }
    }
    func testUnsafeManifestFilenamesAreRejected() throws {
        try withLibrary { library, _ in
            for filename in ["../outside.gif", "/tmp/outside.gif", "nested/loop.gif", "", "library.json", "a\\b.gif"] {
                let item = SavedWallpaper(id: UUID(), filename: filename, displayName: "Loop", importedAt: Date())
                XCTAssertThrowsError(try library.save([item]), filename)
                try FileManager.default.createDirectory(at: library.directory, withIntermediateDirectories: true)
                try JSONEncoder().encode([item]).write(to: library.directory.appendingPathComponent("library.json"))
                XCTAssertThrowsError(try library.load(), filename)
            }
        }
    }

    func testDuplicateIdentitiesAndCopyNamesAreRejected() throws {
        try withLibrary { library, source in
            let item = try XCTUnwrap(try library.adding(source, to: []).first)
            let sameID = SavedWallpaper(id: item.id, filename: "other.gif", displayName: "Other", importedAt: Date())
            let sameCopy = SavedWallpaper(id: UUID(), filename: item.filename.uppercased(), displayName: "Other", importedAt: Date())
            XCTAssertThrowsError(try library.save([item, sameID]))
            XCTAssertThrowsError(try library.save([item, sameCopy]))
            XCTAssertEqual(try library.load(), [item])
        }
    }

    func testUnsupportedImportDoesNotCreateLibrary() throws {
        try withLibrary { library, _ in
            for source in [URL(string: "https://example.com/loop.gif")!, URL(fileURLWithPath: "/tmp/image.png")] {
                XCTAssertThrowsError(try library.adding(source, to: []))
                XCTAssertFalse(FileManager.default.fileExists(atPath: library.directory.path))
            }
        }
    }

    func testDeletionUsesStoredEntryInsteadOfCallerFilename() throws {
        try withLibrary { library, source in
            let items = try library.adding(source, to: [])
            let forged = SavedWallpaper(id: items[0].id, filename: "../My favorite loop.gif", displayName: "Forged", importedAt: Date())
            XCTAssertEqual(try library.deleting(forged, from: items), [])
            XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: library.url(for: items[0]).path))
            let unknown = SavedWallpaper(id: UUID(), filename: "unknown.gif", displayName: "Unknown", importedAt: Date())
            XCTAssertEqual(try library.deleting(unknown, from: []), [])
        }
    }

    func testSearchIgnoresWhitespaceCaseAndAccents() throws {
        let item = SavedWallpaper(id: UUID(), filename: "loop.gif", displayName: "Café Sunrise.gif", importedAt: Date())
        XCTAssertTrue(item.matches(search: "  CAFE\n"))
        XCTAssertTrue(item.matches(search: "   "))
        XCTAssertTrue(item.matches(search: "sunrise"))
        XCTAssertFalse(item.matches(search: "ocean"))
    }

    func testDirectoryWithMediaExtensionCannotBeImported() throws {
        try withLibrary { library, source in
            let folder = source.deletingLastPathComponent().appendingPathComponent("folder.gif")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data("private file".utf8).write(to: folder.appendingPathComponent("notes.txt"))
            XCTAssertThrowsError(try library.adding(folder, to: []))
            XCTAssertFalse(FileManager.default.fileExists(atPath: library.directory.path))
            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("notes.txt").path))
        }
    }

    func testFailedDeletionManifestWritePreservesMediaAndRecoverableIndex() throws {
        try withLibrary { library, source in
            let items = try library.adding(source, to: [])
            let manifest = library.directory.appendingPathComponent("library.json")
            let backup = library.directory.appendingPathComponent("library.backup.json")
            try FileManager.default.moveItem(at: manifest, to: backup)
            try FileManager.default.createDirectory(at: manifest, withIntermediateDirectories: true)
            XCTAssertThrowsError(try library.deleting(items[0], from: items))
            XCTAssertEqual(try Data(contentsOf: library.url(for: items[0])), try Data(contentsOf: source))
            try FileManager.default.removeItem(at: manifest)
            try FileManager.default.moveItem(at: backup, to: manifest)
            XCTAssertEqual(try library.load(), items)
        }
    }

}
