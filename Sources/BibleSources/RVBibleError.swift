import SlidesCore

/// Why an installed Bible (`.rvbible`) can't be listed or loaded: one case per cause, each with its
/// sentence. `file` is the file's name (`rst-ru.rvbible`); `name` is the Bible's own name where the
/// file gives one (its metadata's, else its database's), else the file's name without `.rvbible`.
public enum RVBibleError: ExplainedError, Equatable, Sendable {
    /// Not a ZIP, a file cut short, or a ZIP with neither a database nor the newer layout.
    case notABibleFile(file: String)
    /// ZIP64, another compression, a member past a cap, an offset outside the file, a member that
    /// inflates to another size or fails its CRC-32, a file larger than the cap in all: the archive's own error.
    case damaged(file: String, ZipArchive.Error)
    /// `metadata.xml` and a `USX` folder, no `.sqlite3`: ProPresenter 7.3's format.
    case newerFormat(name: String)
    /// An encrypted member, or a database SQLite can't open.
    case encryptedOrDamaged(name: String)
    /// More than one `.sqlite3` member; a table or column the reader needs is missing, or is a view.
    case unknownDatabase(name: String, reason: String)
    /// A book index outside 1–66, or one given twice.
    case unknownBookOrder(name: String)
    /// A chapter number above 200 or a verse number above 300; `place` as `Песни 1:9999`, the
    /// book by the file's own name.
    case numberOutOfRange(name: String, place: String)
    case noVerses(name: String)
    /// The original couldn't be copied: the system's reason.
    case copyFailed(file: String, reason: String)
    /// The original, its links resolved, isn't a regular file (a folder named `x.rvbible`): nothing is copied.
    case notAFile(file: String)
    /// The cache folder lies inside ProPresenter's folders (PL-2): the refusal's own sentence.
    case refused(String)
    /// `<cacheFolder>/bibles` is a symbolic link (its path): no copy is made through it.
    case copiesFolderIsALink(String)

    public var sentence: String {
        switch self {
        case .notABibleFile(let file): "\"\(file)\" isn't a ProPresenter Bible file"
        case .damaged(let file, let cause): cause.sentence(file: file)
        case .newerFormat(let name): "\"\(name)\" is in ProPresenter's newer Bible format, which the app doesn't read yet"
        case .encryptedOrDamaged(let name): "\"\(name)\" can't be read: its file is encrypted or damaged"
        case .unknownDatabase(let name, let reason): "\"\(name)\" has a database the app doesn't know: \(reason)"
        case .unknownBookOrder(let name): "\"\(name)\" orders its books in a way the app doesn't know"
        case .numberOutOfRange(let name, let place): "\"\(name)\" has a chapter or verse number the app doesn't take: \(place)"
        case .noVerses(let name): "\"\(name)\" holds no verses"
        case .copyFailed(let file, let reason): "can't copy \"\(file)\": \(reason)"
        case .notAFile(let file): "can't copy \"\(file)\": it isn't a file"
        case .refused(let sentence): sentence
        case .copiesFolderIsALink(let folder):
            "refused: the folder for copies \"\(folder)\" is a symbolic link, and a Bible is only copied into a real folder"
        }
    }

    /// The Bible's own name, for the errors that read it before failing: what a listing names the
    /// file by, in place of its file name.
    public var bibleName: String? {
        switch self {
        case .newerFormat(let name), .encryptedOrDamaged(let name), .unknownDatabase(let name, _),
             .unknownBookOrder(let name), .numberOutOfRange(let name, _), .noVerses(let name): name
        default: nil
        }
    }

    public func sentence(themeFile: String) -> String { sentence }
}
