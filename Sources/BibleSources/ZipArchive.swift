import Compression
import Foundation

/// Our own ZIP reader, in memory, for files from outside the app (an `.rvbible`, later a USFM
/// archive). It trusts nothing in the file: the members are the central directory's, each
/// member's data starts after its own local header, every offset and length must lie inside the
/// file, inflating stops at the declared size, the CRC-32 is checked, and members and sizes are
/// capped. A member's name is only a key to choose a member: nothing here touches the file system.
/// Stored and deflated members only; no ZIP64, no encryption, no archive split over disks.
public struct ZipArchive: Sendable {
    public struct Member: Equatable, Sendable {
        /// As the central directory writes it (`../a`, `/a` included): a key, never a path.
        public let name: String
        /// The inflated size the central directory declares.
        public let size: Int
        fileprivate let compressedSize: Int
        fileprivate let method: UInt16
        fileprivate let flags: UInt16
        fileprivate let crc: UInt32
        fileprivate let localHeader: Int
    }

    /// Why an archive or a member isn't read. Each says itself in one sentence that names the file.
    public enum Error: Swift.Error, Equatable, Sendable {
        /// No end record where a ZIP file has one: not a ZIP, a file cut short, or one part of an
        /// archive split over disks.
        case notAZip
        case zip64
        case tooManyMembers(Int)
        /// Declared larger than `maxMemberSize` inflated.
        case tooLarge(member: String)
        /// The declared sizes add up to more than `maxTotalSize`.
        case tooLargeInAll
        /// An offset or a length points outside the file (or the central directory outside itself).
        case outsideTheFile
        case encrypted(member: String)
        /// A method other than stored (0) or deflate (8).
        case unsupportedMethod(member: String, method: Int)
        /// It inflates to more or less than it declares, or its deflate data is damaged.
        case wrongSize(member: String)
        case wrongChecksum(member: String)
        /// The file is larger than `maxTotalSize`: no archive the reader takes is.
        case fileTooLarge

        /// `file`: the archive's file name as the user knows it.
        public func sentence(file: String) -> String {
            let damaged = "\"\(file)\" is damaged, or a kind of ZIP file the app doesn't read: "
            return switch self {
            case .notAZip: "\"\(file)\" isn't a ZIP file, or is cut short"
            case .encrypted(let member): "\"\(file)\" can't be read: its member \"\(member)\" is encrypted"
            case .zip64: damaged + "it is a ZIP64 file"
            case .tooManyMembers(let count): damaged + "it has \(count) members, more than \(ZipArchive.maxMembers)"
            case .tooLarge(let member): damaged + "its member \"\(member)\" is larger than \(ZipArchive.maxMemberSize >> 20) MB"
            case .tooLargeInAll: damaged + "its members are larger than \(ZipArchive.maxTotalSize >> 20) MB in all"
            case .outsideTheFile: damaged + "an offset or a length lies outside the file"
            case .unsupportedMethod(let member, let method):
                damaged + "its member \"\(member)\" is compressed with method \(method), not stored or deflate"
            case .wrongSize(let member): damaged + "its member \"\(member)\" doesn't inflate to the size it declares"
            case .wrongChecksum(let member): damaged + "its member \"\(member)\" fails its CRC-32 check"
            case .fileTooLarge: damaged + "the file is larger than \(ZipArchive.maxTotalSize >> 20) MB"
            }
        }
    }

    public static let maxMembers = 1000
    public static let maxMemberSize = 256 << 20
    public static let maxTotalSize = 512 << 20

    /// Refuses a file larger than `maxTotalSize` before it is read: no archive the reader takes is
    /// larger than what its members may inflate to in all.
    public static func checkSize(_ size: Int) throws(Error) {
        if size > maxTotalSize { throw .fileTooLarge }
    }

    /// In the central directory's order.
    public let members: [Member]
    private let bytes: Data

    /// Reads the end record and the central directory, and checks every member's declared sizes
    /// and local header offset. No member is inflated yet.
    public init(data: Data) throws(Error) {
        try Self.checkSize(data.count)
        let bytes = Data(data)  // Indices from 0, whatever slice was given.
        self.bytes = bytes
        let end = try Self.endRecord(in: bytes)
        if bytes.uint16(end + 4) != 0 || bytes.uint16(end + 6) != 0 { throw .notAZip }
        let count = Int(bytes.uint16(end + 10))
        let directorySize = Int(bytes.uint32(end + 12))
        let directoryStart = Int(bytes.uint32(end + 16))
        if count == 0xFFFF || directorySize == 0xFFFF_FFFF || directoryStart == 0xFFFF_FFFF { throw .zip64 }
        if end >= 20, bytes.uint32(end - 20) == 0x0706_4B50 { throw .zip64 }
        if Int(bytes.uint16(end + 8)) != count { throw .notAZip }
        if count > Self.maxMembers { throw .tooManyMembers(count) }
        guard directoryStart + directorySize <= end else { throw .outsideTheFile }

        var members: [Member] = []
        var total = 0
        var position = directoryStart
        let directoryEnd = directoryStart + directorySize
        for _ in 0..<count {
            guard position + 46 <= directoryEnd, bytes.uint32(position) == 0x0201_4B50 else { throw .outsideTheFile }
            let nameLength = Int(bytes.uint16(position + 28))
            let extraLength = Int(bytes.uint16(position + 30))
            let commentLength = Int(bytes.uint16(position + 32))
            let next = position + 46 + nameLength + extraLength + commentLength
            guard next <= directoryEnd else { throw .outsideTheFile }
            let compressedSize = bytes.uint32(position + 20), size = bytes.uint32(position + 24)
            let localHeader = bytes.uint32(position + 42)
            if compressedSize == 0xFFFF_FFFF || size == 0xFFFF_FFFF || localHeader == 0xFFFF_FFFF { throw .zip64 }
            let nameBytes = bytes[(position + 46)..<(position + 46 + nameLength)]
            let name = String(data: nameBytes, encoding: .utf8) ?? String(decoding: nameBytes, as: UTF8.self)
            guard Int(size) <= Self.maxMemberSize else { throw .tooLarge(member: name) }
            total += Int(size)
            guard total <= Self.maxTotalSize else { throw .tooLargeInAll }
            guard Int(localHeader) + 30 <= directoryStart else { throw .outsideTheFile }
            members.append(Member(
                name: name, size: Int(size), compressedSize: Int(compressedSize), method: bytes.uint16(position + 10),
                flags: bytes.uint16(position + 8), crc: bytes.uint32(position + 16), localHeader: Int(localHeader)
            ))
            position = next
        }
        self.members = members
    }

    /// One member's bytes: stored, or inflated (raw deflate) up to its declared size and no
    /// further, its CRC-32 checked.
    public func data(of member: Member) throws(Error) -> Data {
        if member.flags & 0x41 != 0 || member.method == 99 { throw .encrypted(member: member.name) }
        guard member.method == 0 || member.method == 8 else {
            throw .unsupportedMethod(member: member.name, method: Int(member.method))
        }
        // The data follows the member's own local header, whose lengths can differ from the
        // central directory's.
        let header = member.localHeader
        guard bytes.uint32(header) == 0x0403_4B50 else { throw .outsideTheFile }
        if bytes.uint16(header + 6) & 0x41 != 0 { throw .encrypted(member: member.name) }
        let start = header + 30 + Int(bytes.uint16(header + 26)) + Int(bytes.uint16(header + 28))
        guard start + member.compressedSize <= bytes.count else { throw .outsideTheFile }
        let compressed = bytes[start..<(start + member.compressedSize)]

        let contents: Data
        if member.method == 0 {
            guard member.compressedSize == member.size else { throw .wrongSize(member: member.name) }
            contents = Data(compressed)
        } else {
            guard let inflated = Self.inflate(compressed, size: member.size) else { throw .wrongSize(member: member.name) }
            contents = inflated
        }
        guard CRC32.checksum(contents) == member.crc else { throw .wrongChecksum(member: member.name) }
        return contents
    }

    // MARK: - Reading the file

    /// The end record's offset: the last one whose comment ends exactly at the file's end.
    private static func endRecord(in bytes: Data) throws(Error) -> Int {
        guard bytes.count >= 22 else { throw .notAZip }
        let lowest = max(0, bytes.count - 22 - 0xFFFF)
        for offset in stride(from: bytes.count - 22, through: lowest, by: -1)
        where bytes.uint32(offset) == 0x0605_4B50 && offset + 22 + Int(bytes.uint16(offset + 20)) == bytes.count {
            return offset
        }
        throw .notAZip
    }

    /// Raw deflate into exactly `size` bytes; nil when the data is damaged or gives more or less.
    /// It never inflates more than one chunk past `size`.
    private static func inflate(_ compressed: Data, size: Int) -> Data? {
        let chunk = 64 * 1024
        let stream = UnsafeMutablePointer<compression_stream>.allocate(capacity: 1)
        defer { stream.deallocate() }
        guard compression_stream_init(stream, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else { return nil }
        defer { compression_stream_destroy(stream) }
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: chunk)
        defer { buffer.deallocate() }

        var output = Data()
        return compressed.withUnsafeBytes { (source: UnsafeRawBufferPointer) -> Data? in
            stream.pointee.src_ptr = source.bindMemory(to: UInt8.self).baseAddress ?? UnsafePointer(buffer)
            stream.pointee.src_size = source.count
            while true {
                stream.pointee.dst_ptr = buffer
                stream.pointee.dst_size = chunk
                let status = compression_stream_process(stream, Int32(COMPRESSION_STREAM_FINALIZE.rawValue))
                output.append(buffer, count: chunk - stream.pointee.dst_size)
                if output.count > size { return nil }
                switch status {
                case COMPRESSION_STATUS_END: return output.count == size ? output : nil
                case COMPRESSION_STATUS_OK:
                    // No progress with input left means the data ends too early.
                    if stream.pointee.dst_size == chunk { return nil }
                default: return nil
                }
            }
        }
    }
}

/// CRC-32 as ZIP uses it (polynomial 0xEDB88320).
enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { index in
        (0..<8).reduce(UInt32(index)) { crc, _ in crc & 1 == 1 ? (crc >> 1) ^ 0xEDB8_8320 : crc >> 1 }
    }

    static func checksum(_ data: Data) -> UInt32 {
        ~data.reduce(UInt32(0xFFFF_FFFF)) { crc, byte in table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8) }
    }
}

private extension Data {
    /// Little-endian; 0 past the end, so a short read can't crash (lengths are checked separately).
    func uint16(_ offset: Int) -> UInt16 {
        guard offset >= 0, offset + 2 <= count else { return 0 }
        return UInt16(self[offset]) | UInt16(self[offset + 1]) << 8
    }

    func uint32(_ offset: Int) -> UInt32 {
        guard offset >= 0, offset + 4 <= count else { return 0 }
        return UInt32(uint16(offset)) | UInt32(uint16(offset + 2)) << 16
    }
}
