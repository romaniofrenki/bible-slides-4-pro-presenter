import BibleSources
import Foundation
import Testing
import TestSupport

/// `<cache>/bibles` and what is in it are never trusted: a link is never followed, nothing but a
/// copy's own folder is ever removed, and a file too large to be a Bible is refused before it is copied.
struct CopiesFolderTests {
    private let files = FileManager.default

    private func catalog(_ sandbox: Sandbox) -> TranslationCatalog {
        let store = try! TranslationStore(folder: sandbox.root.appendingPathComponent("Translations"), home: sandbox.root)
        return TranslationCatalog(proPresenterFolders: [sandbox.installed], cacheFolder: sandbox.cache, store: store)
    }

    /// A folder outside the cache with a file and a UUID-named folder in it, as a link's target.
    private func elsewhere(_ sandbox: Sandbox) throws -> URL {
        let folder = sandbox.root.appendingPathComponent("elsewhere")
        try files.createDirectory(at: folder.appendingPathComponent(UUID().uuidString), withIntermediateDirectories: true)
        try Data("keep".utf8).write(to: folder.appendingPathComponent("keep.txt"))
        return folder
    }

    private func listing(_ folder: URL) -> [String] {
        (files.enumerator(atPath: folder.path)?.allObjects as? [String] ?? []).sorted()
    }

    @Test func aCopiesFolderThatIsALinkIsNeverFollowed() async throws {
        let sandbox = Sandbox()
        let target = try elsewhere(sandbox)
        let before = listing(target)
        try files.createDirectory(at: sandbox.cache, withIntermediateDirectories: true)
        let copies = sandbox.cache.appendingPathComponent("bibles")
        try files.createSymbolicLink(at: copies, withDestinationURL: target)
        let file = sandbox.install(madeUp())

        let catalog = catalog(sandbox)
        #expect(listing(target) == before, "the cleanup didn't empty the link's target")

        #expect(readError { _ = try RVBibleReader.read(installed: file, cacheFolder: sandbox.cache) }
            == .copiesFolderIsALink(copies.path))
        #expect(readError { _ = try RVBibleReader.metadata(installed: file, cacheFolder: sandbox.cache) }
            == .copiesFolderIsALink(copies.path))
        let entry = await catalog.entries().first { $0.id == "propresenter:made-up" }
        #expect(entry?.state == .unavailable(RVBibleError.copiesFolderIsALink(copies.path).sentence))
        #expect(listing(target) == before, "nothing was written into the link's target")
        #expect(RVBibleError.copiesFolderIsALink("/c/bibles").sentence
            == "refused: the folder for copies \"/c/bibles\" is a symbolic link, and a Bible is only copied into a real folder")
    }

    @Test func theCleanupRemovesOnlyCopiesFoldersAndFollowsNoLink() throws {
        let sandbox = Sandbox()
        let target = try elsewhere(sandbox)
        let before = listing(target)
        let copies = sandbox.cache.appendingPathComponent("bibles")
        let leftover = copies.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: leftover, withIntermediateDirectories: true)
        try Data("left by a crash".utf8).write(to: leftover.appendingPathComponent("bible.sqlite3"))
        try files.createDirectory(at: copies.appendingPathComponent("keep"), withIntermediateDirectories: true)
        try Data("not a copy".utf8).write(to: copies.appendingPathComponent("notes.txt"))
        let link = UUID().uuidString
        try files.createSymbolicLink(at: copies.appendingPathComponent(link), withDestinationURL: target)

        _ = catalog(sandbox)

        #expect(try files.contentsOfDirectory(atPath: copies.path).sorted() == [link, "keep", "notes.txt"].sorted())
        #expect(listing(target) == before)
    }

    /// A file larger than an archive may inflate to in all is refused before it is copied. The
    /// file is sparse: its size is set, no bytes are written.
    @Test func aFileAboveTheCapIsRefusedBeforeItIsCopied() throws {
        let sandbox = Sandbox()
        let file = sandbox.installed.appendingPathComponent("huge.rvbible")
        files.createFile(atPath: file.path, contents: nil)
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: UInt64(ZipArchive.maxTotalSize + 1))
        try handle.close()

        let error = readError { _ = try RVBibleReader.read(installed: file, cacheFolder: sandbox.cache) }
        #expect(error == .damaged(file: "huge.rvbible", .fileTooLarge))
        #expect(error?.sentence == "\"huge.rvbible\" is damaged, or a kind of ZIP file the app doesn't read: "
            + "the file is larger than 512 MB")
        #expect(!files.fileExists(atPath: sandbox.cache.appendingPathComponent("bibles").path), "nothing was copied")
    }

    /// A folder named like a Bible is refused before anything is copied: only a file is copied.
    @Test func aFolderNamedLikeABibleIsRefusedAndNothingIsCopied() throws {
        let sandbox = Sandbox()
        let folder = sandbox.installed.appendingPathComponent("x.rvbible")
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("слово".utf8).write(to: folder.appendingPathComponent("inside.txt"))

        let error = readError { _ = try RVBibleReader.read(installed: folder, cacheFolder: sandbox.cache) }
        #expect(error == .notAFile(file: "x.rvbible"))
        #expect(error?.sentence == "can't copy \"x.rvbible\": it isn't a file")
        #expect(readError { _ = try RVBibleReader.metadata(installed: folder, cacheFolder: sandbox.cache) }
            == .notAFile(file: "x.rvbible"))
        #expect(!files.fileExists(atPath: sandbox.cache.appendingPathComponent("bibles").path), "nothing was copied")
    }

    /// A link to a Bible is read through a copy of the file it points to; the file is unchanged.
    @Test func aLinkToABibleIsReadAndItsTargetIsUnchanged() throws {
        let sandbox = Sandbox()
        let target = sandbox.install(madeUp(), as: "target.rvbible")
        let bytes = try Data(contentsOf: target)
        let date = try files.attributesOfItem(atPath: target.path)[.modificationDate] as? Date
        let link = sandbox.root.appendingPathComponent("link.rvbible")
        try files.createSymbolicLink(at: link, withDestinationURL: target)

        let bible = try RVBibleReader.read(installed: link, cacheFolder: sandbox.cache)

        #expect(bible.data.info.id == "propresenter:link")
        #expect(bible.data.books.count == 3)
        #expect(try Data(contentsOf: target) == bytes)
        #expect(try files.attributesOfItem(atPath: target.path)[.modificationDate] as? Date == date)
        #expect(try files.destinationOfSymbolicLink(atPath: link.path) == target.path)
        #expect(try files.contentsOfDirectory(atPath: sandbox.cache.appendingPathComponent("bibles").path).isEmpty)
    }

    @Test func theArchiveRefusesAFileAboveTheCap() {
        #expect(throws: ZipArchive.Error.fileTooLarge) { try ZipArchive.checkSize(ZipArchive.maxTotalSize + 1) }
        #expect(throws: Never.self) { try ZipArchive.checkSize(ZipArchive.maxTotalSize) }
    }
}
