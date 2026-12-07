import Testing
import SlidesCore

private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: Book(code: code)!, chapter: chapter, verse: verse)
}

/// Loaded once for the whole suite: the files are a few megabytes each.
private let synodal = Result { try BundledTranslations.load("russyn") }
private let kjv = Result { try BundledTranslations.load("kjv") }

/// The known pairs, with the real tables and the bundled translations' numberings, each in both
/// directions. Locations only: a mapped verse the other translation lacks is dropped, as the
/// passage builder does.
struct VerseMapperBundledTests {
    private func toKJV(_ location: VerseLocation, existing: Bool = true) throws -> [VerseLocation] {
        try map(location, from: synodal.get(), to: kjv.get(), existing: existing)
    }

    private func toSynodal(_ location: VerseLocation, existing: Bool = true) throws -> [VerseLocation] {
        try map(location, from: kjv.get(), to: synodal.get(), existing: existing)
    }

    private func map(_ location: VerseLocation, from: TranslationData, to: TranslationData,
                     existing: Bool) throws -> [VerseLocation] {
        let mapped = try VerseMapper(from: from.translation.numbering, to: to.translation.numbering).map(location)
        return existing ? mapped.filter { to.text(at: $0) != nil } : mapped
    }

    @Test func psalm22IsTheKJVsPsalm23TitleAndAll() throws {
        for verse in 0...6 {
            #expect(try toKJV(at("PSA", 22, verse)) == [at("PSA", 23, verse)])
            #expect(try toSynodal(at("PSA", 23, verse)) == [at("PSA", 22, verse)])
        }
    }

    @Test func psalm50() throws {
        // The Synodal's title is two verses, 50:1 and 50:2; the KJV's title 51:0 holds both. The
        // published table paired 51:0 with 50:2 only; our `eng` table pairs it with both.
        #expect(try toKJV(at("PSA", 50, 1)) == [at("PSA", 51, 0)])
        #expect(try toKJV(at("PSA", 50, 2)) == [at("PSA", 51, 0)])
        #expect(try toSynodal(at("PSA", 51, 0)) == [at("PSA", 50, 1), at("PSA", 50, 2)])
        #expect(try toKJV(at("PSA", 50, 3)) == [at("PSA", 51, 1)])
        #expect(try toSynodal(at("PSA", 51, 1)) == [at("PSA", 50, 3)])
    }

    @Test func romans14EndsWithTheKJVsRomans16Doxology() throws {
        for verse in 24...26 {
            #expect(try toKJV(at("ROM", 14, verse)) == [at("ROM", 16, verse + 1)])
            #expect(try toSynodal(at("ROM", 16, verse + 1)) == [at("ROM", 14, verse)])
        }
    }

    @Test func aVerseBothNumberAlikeMapsToItself() throws {
        #expect(try toKJV(at("JHN", 3, 16)) == [at("JHN", 3, 16)])
        #expect(try toSynodal(at("JHN", 3, 16)) == [at("JHN", 3, 16)])
    }

    @Test func theSynodalsCorrections() throws {
        #expect(try toKJV(at("PRO", 13, 15)) == [at("PRO", 13, 14)])
        #expect(try toSynodal(at("PRO", 13, 14)) == [at("PRO", 13, 15)])
        #expect(try toKJV(at("PRO", 13, 14)) == [])
        #expect(try toKJV(at("JOS", 24, 34)) == [])
    }

    @Test func theKJVsCorrections() throws {
        #expect(try toSynodal(at("3JN", 1, 14)) == [at("3JN", 1, 14), at("3JN", 1, 15)])
        #expect(try toKJV(at("3JN", 1, 14)) == [at("3JN", 1, 14)])
        #expect(try toKJV(at("3JN", 1, 15)) == [at("3JN", 1, 14)])
        // The KJV's 13:1 holds the scheme's 12:18 and 13:1, so it maps to the Synodal's 12:18 and
        // 13:1; the bundled Synodal has no 12:18 (its 13:1 holds that text), so only 13:1 stays.
        #expect(try toSynodal(at("REV", 13, 1), existing: false) == [at("REV", 12, 18), at("REV", 13, 1)])
        #expect(try toSynodal(at("REV", 13, 1)) == [at("REV", 13, 1)])
        #expect(try toKJV(at("REV", 12, 18), existing: false) == [at("REV", 12, 18), at("REV", 13, 1)])
        #expect(try toKJV(at("REV", 13, 1)) == [at("REV", 13, 1)])
        #expect(try toSynodal(at("REV", 12, 17)) == [at("REV", 12, 17)])
        #expect(try toKJV(at("REV", 12, 17)) == [at("REV", 12, 17)])
    }
}
