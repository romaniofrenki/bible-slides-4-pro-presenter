import Foundation

/// The text of a file dropped on the Paste screen: a list is a small plain-text file, so anything
/// else is refused with the reason, before the text area is touched.
///
/// Read are files of at most 1 MB in UTF-8 (with or without its byte order mark) or in UTF-16 with
/// its byte order mark; Windows and old Mac line ends become `\n`. A file holding a NUL byte, or
/// one that is neither, isn't text.
enum DroppedFile {
    /// The largest file taken: 1 MB.
    static let largest = 1 << 20

    enum Refusal: Error, Equatable {
        case unreadable(name: String)
        case tooLarge(name: String)
        case notText(name: String)

        /// The one sentence the Paste screen shows.
        var sentence: String {
            switch self {
            case .unreadable(let name): "Can't read the file \"\(name)\""
            case .tooLarge(let name): "The file \"\(name)\" is larger than 1 MB: too large for a list"
            case .notText(let name): "The file \"\(name)\" isn't text"
            }
        }
    }

    /// The file's text, or why it isn't taken.
    static func text(of file: URL) throws(Refusal) -> String {
        let name = file.lastPathComponent
        let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard file.isFileURL, values?.isRegularFile == true, let size = values?.fileSize else {
            throw .unreadable(name: name)
        }
        guard size <= largest else { throw .tooLarge(name: name) }
        guard let data = try? Data(contentsOf: file) else { throw .unreadable(name: name) }
        guard data.count <= largest else { throw .tooLarge(name: name) }
        guard let text = decoded(data), !text.contains("\u{0}" as Character) else { throw .notText(name: name) }
        return text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }

    /// UTF-16 when the data starts with its byte order mark, else strict UTF-8 without its mark.
    private static func decoded(_ data: Data) -> String? {
        let utf16Marks: [[UInt8]] = [[0xFF, 0xFE], [0xFE, 0xFF]]
        if utf16Marks.contains(where: { data.starts(with: $0) }) {
            return String(data: data, encoding: .utf16)
        }
        let utf8 = data.starts(with: [0xEF, 0xBB, 0xBF]) ? data.dropFirst(3) : data
        // Nil for bytes that aren't UTF-8.
        return String(data: utf8, encoding: .utf8)
    }
}
