import BibleSources
import Foundation
import Testing
import TestSupport

private typealias Member = ZipWriter.Member

private let words = Data(String(repeating: "слово и дело, ", count: 200).utf8)

private func archive(_ members: [Member], _ change: (inout ZipWriter) -> Void = { _ in }) throws(ZipArchive.Error) -> ZipArchive {
    var writer = ZipWriter(members)
    change(&writer)
    return try ZipArchive(data: writer.data())
}

/// The archive's error that `body` throws; nil when it throws none or another.
private func error(_ body: () throws -> Void) -> ZipArchive.Error? {
    do {
        try body()
        return nil
    } catch {
        return error as? ZipArchive.Error
    }
}

struct ZipArchiveTests {
    @Test func readsStoredAndDeflatedMembersInTheCentralDirectorysOrder() throws {
        let zip = try archive([Member("a.txt", Data("stored".utf8), deflate: false), Member("b.sqlite3", words)])
        #expect(zip.members.map(\.name) == ["a.txt", "b.sqlite3"])
        #expect(zip.members.map(\.size) == [6, words.count])
        #expect(try zip.data(of: zip.members[0]) == Data("stored".utf8))
        #expect(try zip.data(of: zip.members[1]) == words)
    }

    @Test func emptyMembersRead() throws {
        let zip = try archive([Member("empty", Data(), deflate: false), Member("empty2", Data())])
        #expect(try zip.data(of: zip.members[0]).isEmpty)
        #expect(try zip.data(of: zip.members[1]).isEmpty)
    }

    /// The installed files' metadata member has a data descriptor: its local header says 0 for
    /// the sizes, so the central directory's are used.
    @Test func sizesComeFromTheCentralDirectoryWhenTheLocalHeaderHasADataDescriptor() throws {
        var member = Member("rvmetadata.xml", words)
        member.flags = 0x08
        let zip = try archive([member, Member("next", Data("after".utf8))])
        #expect(try zip.data(of: zip.members[0]) == words)
        #expect(try zip.data(of: zip.members[1]) == Data("after".utf8))
    }

    /// The data starts after the member's own local header, whose extra field can be longer
    /// than the central directory's.
    @Test func dataStartsAfterTheLocalHeadersOwnExtraField() throws {
        var member = Member("a", words)
        member.localExtra = Data(repeating: 0xAB, count: 37)
        member.centralExtra = Data(repeating: 0xCD, count: 4)
        let zip = try archive([member])
        #expect(try zip.data(of: zip.members[0]) == words)
    }

    /// A name is only a key: `../` and a leading `/` are kept as written and change nothing.
    @Test func namesWithParentFoldersOrALeadingSlashAreOnlyNames() throws {
        let zip = try archive([Member("../../escape.sqlite3", words), Member("/etc/rvmetadata.xml", Data("x".utf8))])
        #expect(zip.members.map(\.name) == ["../../escape.sqlite3", "/etc/rvmetadata.xml"])
        #expect(try zip.data(of: zip.members[0]) == words)
    }

    @Test func aCommentAfterTheEndRecordIsAllowed() throws {
        let zip = try archive([Member("a", words)]) { $0.comment = Data("a comment".utf8) }
        #expect(try zip.data(of: zip.members[0]) == words)
    }

    // MARK: - Files that aren't read

    @Test func notAZipOrCutShort() throws {
        let whole = ZipWriter([Member("a", words)]).data()
        #expect(error { _ = try ZipArchive(data: Data("not a zip at all".utf8)) } == .notAZip)
        #expect(error { _ = try ZipArchive(data: Data()) } == .notAZip)
        #expect(error { _ = try ZipArchive(data: whole.prefix(whole.count - 10)) } == .notAZip)
        #expect(error { _ = try ZipArchive(data: whole.prefix(whole.count / 2)) } == .notAZip)
    }

    @Test func zip64IsRefused() {
        #expect(error { _ = try archive([Member("a", words)]) { $0.zip64Locator = true } } == .zip64)
        #expect(error { _ = try archive([Member("a", words)]) { $0.declaredCount = 0xFFFF } } == .zip64)
        var huge = Member("a", words)
        huge.declaredSize = 0xFFFF_FFFF
        #expect(error { _ = try archive([huge]) } == .zip64)
    }

    @Test func atMostAThousandMembers() throws {
        let tiny = (0..<1000).map { Member("m\($0)", Data("x".utf8), deflate: false) }
        #expect(try archive(tiny).members.count == 1000)
        let tooMany = tiny + [Member("one more", Data("x".utf8), deflate: false)]
        #expect(error { _ = try archive(tooMany) } == .tooManyMembers(1001))
    }

    @Test func aMemberAbove256MBOrMembersAbove512MBInAllAreRefused() {
        var big = Member("big", words)
        big.declaredSize = 256 * 1024 * 1024 + 1
        #expect(error { _ = try archive([big]) } == .tooLarge(member: "big"))
        let parts = (0..<3).map { index in
            var part = Member("part\(index)", words)
            part.declaredSize = 200 * 1024 * 1024
            return part
        }
        #expect(error { _ = try archive(parts) } == .tooLargeInAll)
    }

    @Test func anOffsetPastTheEndIsRefused() {
        var member = Member("a", words)
        member.localOffset = 10_000_000
        #expect(error { _ = try archive([member]) } == .outsideTheFile)
        #expect(error { _ = try archive([Member("a", words)]) { $0.centralOffset = 10_000_000 } } == .outsideTheFile)
    }

    @Test func aCompressedSizePastTheEndIsRefused() throws {
        var member = Member("a", words)
        member.declaredCompressedSize = 9_000_000
        let zip = try archive([member])
        #expect(error { _ = try zip.data(of: zip.members[0]) } == .outsideTheFile)
    }

    /// Inflating stops at the declared size: a member that would give more is refused without
    /// inflating the rest.
    @Test func aMemberThatInflatesPastItsDeclaredSizeIsRefused() throws {
        var member = Member("bomb", Data(repeating: 0, count: 500_000))
        member.declaredSize = 1000
        let zip = try archive([member])
        #expect(error { _ = try zip.data(of: zip.members[0]) } == .wrongSize(member: "bomb"))
    }

    @Test func aMemberThatInflatesToLessThanItsDeclaredSizeIsRefused() throws {
        var member = Member("short", words)
        member.declaredSize = UInt32(words.count + 1)
        let zip = try archive([member])
        #expect(error { _ = try zip.data(of: zip.members[0]) } == .wrongSize(member: "short"))
    }

    @Test func aStoredMemberWhoseSizesDifferIsRefused() throws {
        var member = Member("stored", words, deflate: false)
        member.declaredSize = UInt32(words.count - 1)
        let zip = try archive([member])
        #expect(error { _ = try zip.data(of: zip.members[0]) } == .wrongSize(member: "stored"))
    }

    @Test func damagedDeflateDataIsRefused() throws {
        var member = Member("garbage", Data(repeating: 0xFF, count: 64), deflate: false)
        member.method = 8
        member.declaredSize = 1000
        let zip = try archive([member])
        #expect(error { _ = try zip.data(of: zip.members[0]) } == .wrongSize(member: "garbage"))
    }

    @Test func aWrongCRC32IsRefused() throws {
        var member = Member("a", words)
        member.crc = 0x1234_5678
        let zip = try archive([member])
        #expect(error { _ = try zip.data(of: zip.members[0]) } == .wrongChecksum(member: "a"))
    }

    @Test func anEncryptedMemberIsRefusedWhenRead() throws {
        var member = Member("secret.sqlite3", words)
        member.flags = 0x01
        let zip = try archive([member, Member("rvmetadata.xml", Data("x".utf8))])
        #expect(error { _ = try zip.data(of: zip.members[0]) } == .encrypted(member: "secret.sqlite3"))
        #expect(try zip.data(of: zip.members[1]) == Data("x".utf8))
    }

    @Test func anotherCompressionMethodIsRefused() throws {
        var member = Member("a", words)
        member.method = 12
        let zip = try archive([member])
        #expect(error { _ = try zip.data(of: zip.members[0]) } == .unsupportedMethod(member: "a", method: 12))
    }

    @Test func eachErrorSaysItselfInASentence() {
        let file = "rst-ru.rvbible"
        let damaged = "\"rst-ru.rvbible\" is damaged, or a kind of ZIP file the app doesn't read: "
        #expect(ZipArchive.Error.notAZip.sentence(file: file) == "\"rst-ru.rvbible\" isn't a ZIP file, or is cut short")
        #expect(ZipArchive.Error.encrypted(member: "b.sqlite3").sentence(file: file)
            == "\"rst-ru.rvbible\" can't be read: its member \"b.sqlite3\" is encrypted")
        #expect(ZipArchive.Error.zip64.sentence(file: file) == damaged + "it is a ZIP64 file")
        #expect(ZipArchive.Error.tooManyMembers(1001).sentence(file: file) == damaged + "it has 1001 members, more than 1000")
        #expect(ZipArchive.Error.tooLarge(member: "a").sentence(file: file) == damaged + "its member \"a\" is larger than 256 MB")
        #expect(ZipArchive.Error.tooLargeInAll.sentence(file: file) == damaged + "its members are larger than 512 MB in all")
        #expect(ZipArchive.Error.outsideTheFile.sentence(file: file) == damaged + "an offset or a length lies outside the file")
        #expect(ZipArchive.Error.unsupportedMethod(member: "a", method: 12).sentence(file: file)
            == damaged + "its member \"a\" is compressed with method 12, not stored or deflate")
        #expect(ZipArchive.Error.wrongSize(member: "a").sentence(file: file)
            == damaged + "its member \"a\" doesn't inflate to the size it declares")
        #expect(ZipArchive.Error.wrongChecksum(member: "a").sentence(file: file) == damaged + "its member \"a\" fails its CRC-32 check")
    }
}
