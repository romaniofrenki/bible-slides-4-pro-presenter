import Compression
import Foundation

/// Writes small ZIP files for tests: stored or deflated members, and every field a hostile file
/// could lie in (declared sizes, CRC-32, flags, method, offsets, extra fields, the member count).
/// Test-only: the app reads ZIP files, it never writes one.
public struct ZipWriter {
    public struct Member {
        public var name: String
        /// The member's bytes before compression.
        public var contents: Data
        public var deflate: Bool
        /// The general-purpose flags (bit 0: encrypted; bit 3: sizes in a data descriptor).
        public var flags: UInt16 = 0
        /// The method written; nil writes 0 (stored) or 8 (deflate) as `deflate` says.
        public var method: UInt16?
        /// The uncompressed size the headers declare; nil declares the true size.
        public var declaredSize: UInt32?
        /// The CRC-32 the headers declare; nil declares the true one.
        public var crc: UInt32?
        /// The compressed size the headers declare; nil declares the true one.
        public var declaredCompressedSize: UInt32?
        /// Extra-field bytes in the local header, which may differ from the central directory's.
        public var localExtra = Data()
        public var centralExtra = Data()
        /// The local header's offset written in the central directory; nil writes the true one.
        public var localOffset: UInt32?

        public init(_ name: String, _ contents: Data, deflate: Bool = true) {
            self.name = name
            self.contents = contents
            self.deflate = deflate
        }
    }

    public var members: [Member]
    /// The member count the end record declares (both fields); nil declares the true count.
    public var declaredCount: UInt16?
    /// The central directory's offset in the end record; nil writes the true one.
    public var centralOffset: UInt32?
    /// Puts a ZIP64 end-record locator before the end record.
    public var zip64Locator = false
    public var comment = Data()

    public init(_ members: [Member]) {
        self.members = members
    }

    public func data() -> Data {
        var out = Data()
        var central = Data()
        for member in members {
            let compressed = member.deflate ? Self.deflated(member.contents) : member.contents
            let crc = member.crc ?? Self.crc32(member.contents)
            let size = member.declaredSize ?? UInt32(member.contents.count)
            let compressedSize = member.declaredCompressedSize ?? UInt32(compressed.count)
            let method = member.method ?? (member.deflate ? 8 : 0)
            let name = Data(member.name.utf8)
            let offset = UInt32(out.count)
            let descriptor = member.flags & 0x08 != 0

            out.append(le32: 0x0403_4B50)
            out.append(le16: 20)
            out.append(le16: member.flags | 0x0800)
            out.append(le16: method)
            out.append(le16: 0)
            out.append(le16: 0)
            out.append(le32: descriptor ? 0 : crc)
            out.append(le32: descriptor ? 0 : compressedSize)
            out.append(le32: descriptor ? 0 : size)
            out.append(le16: UInt16(name.count))
            out.append(le16: UInt16(member.localExtra.count))
            out.append(name)
            out.append(member.localExtra)
            out.append(compressed)
            if descriptor {
                out.append(le32: 0x0807_4B50)
                out.append(le32: crc)
                out.append(le32: compressedSize)
                out.append(le32: size)
            }

            central.append(le32: 0x0201_4B50)
            central.append(le16: 20)
            central.append(le16: 20)
            central.append(le16: member.flags | 0x0800)
            central.append(le16: method)
            central.append(le16: 0)
            central.append(le16: 0)
            central.append(le32: crc)
            central.append(le32: compressedSize)
            central.append(le32: size)
            central.append(le16: UInt16(name.count))
            central.append(le16: UInt16(member.centralExtra.count))
            central.append(le16: 0)
            central.append(le16: 0)
            central.append(le16: 0)
            central.append(le32: 0)
            central.append(le32: member.localOffset ?? offset)
            central.append(name)
            central.append(member.centralExtra)
        }
        let centralStart = UInt32(out.count)
        out.append(central)
        if zip64Locator {
            out.append(le32: 0x0706_4B50)
            out.append(le32: 0)
            out.append(Data(count: 8))
            out.append(le32: 1)
        }
        let count = declaredCount ?? UInt16(members.count)
        out.append(le32: 0x0605_4B50)
        out.append(le16: 0)
        out.append(le16: 0)
        out.append(le16: count)
        out.append(le16: count)
        out.append(le32: UInt32(central.count))
        out.append(le32: centralOffset ?? centralStart)
        out.append(le16: UInt16(comment.count))
        out.append(comment)
        return out
    }

    /// Raw deflate (RFC 1951), as a ZIP member holds it.
    public static func deflated(_ data: Data) -> Data {
        guard !data.isEmpty else { return Data([0x03, 0x00]) }
        let capacity = data.count + 1024
        var output = Data(count: capacity)
        let written = output.withUnsafeMutableBytes { destination in
            data.withUnsafeBytes { source in
                compression_encode_buffer(
                    destination.bindMemory(to: UInt8.self).baseAddress!, capacity,
                    source.bindMemory(to: UInt8.self).baseAddress!, data.count, nil, COMPRESSION_ZLIB
                )
            }
        }
        precondition(written > 0, "deflate failed")
        return output.prefix(written)
    }

    public static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 { crc = crc & 1 == 1 ? (crc >> 1) ^ 0xEDB8_8320 : crc >> 1 }
        }
        return ~crc
    }
}

extension Data {
    mutating func append(le16 value: UInt16) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }

    mutating func append(le32 value: UInt32) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
