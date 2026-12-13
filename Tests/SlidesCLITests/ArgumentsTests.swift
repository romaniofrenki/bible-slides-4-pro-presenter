import SlidesCore
@testable import SlidesCLI
import Testing

@Suite("make's arguments")
struct ArgumentsTests {
    @Test func readsEveryOption() async throws {
        let arguments = try MakeArguments([
            "list.txt", "-o", "out/Sunday.pro", "--theme", "theme/Theme", "--translation", "russyn",
            "--mode", "verse", "--reference", "passage", "--no-verse-numbers", "--name", "Sunday service",
            "--break", "2=3,5", "--break", "4=6:1", "--break", "2=7", "--color", "2=#3A7BD5", "--color", "1=#ff0000",
            "--fixed-reference", "--translation-name", "--force",
        ])
        #expect(arguments.list == "list.txt")
        #expect(arguments.output == "out/Sunday.pro")
        #expect(arguments.printDeck == false)
        #expect(arguments.theme == "theme/Theme")
        #expect(arguments.translation == "russyn")
        #expect(arguments.mode == .onePerVerse)
        #expect(arguments.referenceMode == .passage)
        #expect(arguments.showVerseNumbers == false)
        #expect(arguments.name == "Sunday service")
        #expect(arguments.breaks == [
            MakeArguments.Break(entry: 2, verses: [.init(chapter: nil, verse: 3), .init(chapter: nil, verse: 5)]),
            MakeArguments.Break(entry: 4, verses: [.init(chapter: 6, verse: 1)]),
            MakeArguments.Break(entry: 2, verses: [.init(chapter: nil, verse: 7)]),
        ])
        #expect(arguments.colors == [
            MakeArguments.Color(entry: 2, color: RGBAColor(red: 0x3A / 255, green: 0x7B / 255, blue: 0xD5 / 255, alpha: 1)),
            MakeArguments.Color(entry: 1, color: RGBAColor(red: 1, green: 0, blue: 0, alpha: 1)),
        ])
        #expect(!arguments.referenceFollowsText)
        #expect(arguments.showTranslationName)
        #expect(arguments.force)
    }

    @Test func defaults() async throws {
        let arguments = try MakeArguments(["list.txt", "--print-deck"])
        #expect(arguments.output == nil)
        #expect(arguments.printDeck)
        #expect(arguments.theme == nil)
        #expect(arguments.translation == "russyn")
        #expect(arguments.mode == .joinIfFits)
        #expect(arguments.referenceMode == .slide)
        #expect(arguments.showVerseNumbers)
        #expect(arguments.name == nil)
        #expect(arguments.breaks.isEmpty)
        #expect(arguments.colors.isEmpty)
        #expect(arguments.referenceFollowsText)
        #expect(!arguments.showTranslationName)
        #expect(!arguments.force)
    }

    @Test func readsTheTranslationOptions() async throws {
        let both = try MakeArguments(["list.txt", "--print-deck", "--translation", "russyn", "--translation2", "kjv", "--typed-in", "kjv"])
        #expect(both.translation == "russyn")
        #expect(both.translation2 == "kjv")
        #expect(both.typedIn == "kjv")
        // Without them: one language, typed in language 1's numbering.
        let none = try MakeArguments(["list.txt", "--print-deck"])
        #expect(none.translation2 == nil)
        #expect(none.typedIn == nil)
    }

    @Test func translationOptionsNeedAValueAndAreGivenOnce() {
        expectError(["list.txt", "--print-deck", "--translation2"], "--translation2 needs a value")
        expectError(["list.txt", "--print-deck", "--typed-in"], "--typed-in needs a value")
        for option in ["--translation", "--translation2", "--typed-in"] {
            expectError(["list.txt", "--print-deck", option, "kjv", option, "russyn"], "\(option) is given more than once")
        }
    }

    @Test func usageNamesTheTranslationOptions() {
        #expect(MakeArguments.usage.contains("[--translation <id|path>] [--translation2 <id|path>] [--typed-in <id|path>]"))
    }

    @Test func usageNamesTheTranslationNameOption() {
        #expect(MakeArguments.usage.contains("[--translation-name]"))
    }

    @Test func usageNamesTheFixedReferenceOption() {
        #expect(MakeArguments.usage.contains("[--fixed-reference]"))
    }

    @Test func missingListIsAnError() {
        expectError(["-o", "a.pro"], "no list file given")
        expectError([], "no list file given")
    }

    @Test func needsExactlyOneOfOutputAndPrintDeck() {
        expectError(["list.txt"], "give either -o <file.pro> or --print-deck")
        expectError(["list.txt", "-o", "a.pro", "--print-deck"], "give either -o <file.pro> or --print-deck, not both")
    }

    @Test func unknownOptionIsAnError() {
        expectError(["list.txt", "--print-deck", "--colour", "1=#000000"], "unknown option --colour")
        expectError(["list.txt", "other.txt", "--print-deck"], "more than one list file: list.txt, other.txt")
        expectError(["list.txt", "-o"], "-o needs a value")
        expectError(["list.txt", "--print-deck", "--mode", "fast"], "--mode is join, verse or fill, not fast")
        expectError(["list.txt", "--print-deck", "--reference", "x"], "--reference is slide, passage, last or none, not x")
    }

    @Test func badColorAndBadBreakAreErrors() {
        for bad in ["2=3A7BD5", "2=#3A7BD", "2=#3A7BDZ", "x=#3A7BD5", "0=#3A7BD5", "#3A7BD5"] {
            expectError(["list.txt", "--print-deck", "--color", bad],
                        "--color \(bad): write it as <entry>=#RRGGBB, entries counted from 1")
        }
        for bad in ["2", "2=", "=3", "0=3", "2=3,", "2=a", "2=3:", "2=:4", "2=0", "2=1:2:3"] {
            expectError(["list.txt", "--print-deck", "--break", bad],
                        "--break \(bad): write it as <entry>=<verse>[,<verse>…], a verse as 5 or 6:1, counted from 1")
        }
    }

    @Test func joinAndAloneAreReadLikeBreakInTheOrderGiven() async throws {
        let arguments = try MakeArguments([
            "list.txt", "--print-deck", "--join", "2=3,5", "--break", "1=4", "--alone", "4=6:1,7", "--join", "1=2",
        ])
        #expect(arguments.breaks == [
            MakeArguments.Break(entry: 2, verses: [.init(chapter: nil, verse: 3), .init(chapter: nil, verse: 5)],
                                decision: .joinPrevious),
            MakeArguments.Break(entry: 1, verses: [.init(chapter: nil, verse: 4)]),
            MakeArguments.Break(entry: 4, verses: [.init(chapter: 6, verse: 1), .init(chapter: nil, verse: 7)],
                                decision: .alone),
            MakeArguments.Break(entry: 1, verses: [.init(chapter: nil, verse: 2)], decision: .joinPrevious),
        ])
        #expect(arguments.breaks.map(\.option) == ["--join", "--break", "--alone", "--join"])
    }

    @Test func badJoinAndBadAloneAreErrorsNamingTheirOption() {
        for option in ["--join", "--alone"] {
            for bad in ["2", "2=", "=3", "0=3", "2=3,", "2=a", "2=:4", "2=1:2:3"] {
                expectError(["list.txt", "--print-deck", option, bad],
                            "\(option) \(bad): write it as <entry>=<verse>[,<verse>…], a verse as 5 or 6:1, counted from 1")
            }
            expectError(["list.txt", "--print-deck", option], "\(option) needs a value")
        }
    }

    @Test func theUsageNamesJoinAndAlone() {
        #expect(MakeArguments.usage.contains("[--join <entry>=<verse>[,<verse>…]]…"))
        #expect(MakeArguments.usage.contains("[--alone <entry>=<verse>[,<verse>…]]…"))
    }

    private func expectError(_ arguments: [String], _ message: String, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(throws: ArgumentError(message), sourceLocation: sourceLocation) { try MakeArguments(arguments) }
    }
}
