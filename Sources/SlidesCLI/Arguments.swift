import SlidesCore

/// A command line that can't be read; the message says why, in words for the user.
struct ArgumentError: Error, Equatable {
    var message: String

    init(_ message: String) {
        self.message = message
    }
}

/// What `slides-cli make` was asked to do, read by hand from its arguments (no parser package).
/// Values are only read here; whether a file exists or an entry has a verse is the command's job.
struct MakeArguments: Equatable {
    /// One `--break`, `--join` or `--alone` (SPL-4): a decision on these verses of the entry: a new
    /// slide before each, each joined to the slide before, or each on a slide of its own.
    struct Break: Equatable {
        struct Verse: Equatable {
            /// Nil when written without one (`5`).
            var chapter: Int?
            var verse: Int
        }

        /// From 1, across the whole list.
        var entry: Int
        var verses: [Verse]
        var decision: BreakDecision = .newSlide

        /// The option that gives this decision: `--break`, `--join`, `--alone`.
        var option: String { Self.options.first { $0.value == decision }!.key }

        /// The three options and their decisions.
        static let options: KeyValuePairs<String, BreakDecision> = ["--break": .newSlide, "--join": .joinPrevious,
                                                                    "--alone": .alone]
    }

    /// One `--mode <entry>=<mode>`: that entry's own mode (SPL-7).
    struct EntryMode: Equatable {
        var entry: Int
        var mode: SplitMode
    }

    /// `--mode`'s values, as written.
    static let modeNames: KeyValuePairs<String, SplitMode> = ["join": .joinIfFits, "verse": .onePerVerse,
                                                               "lines": .joinOneLiners, "fill": .fillSlides]

    /// A mode's value as written: `verse`.
    static func name(of mode: SplitMode) -> String {
        modeNames.first { $0.value == mode }!.key
    }

    /// One `--color`.
    struct Color: Equatable {
        var entry: Int
        var color: RGBAColor
    }

    static let usage = """
        usage: slides-cli make <list.txt> (-o <file.pro> | --print-deck) [--theme <file>] [--preset <file>] \
        [--translation <id|path>] [--translation2 <id|path>] [--typed-in <id|path>] \
        [--mode join|verse|lines|fill] [--mode <entry>=join|verse|lines|fill]… [--reference slide|passage|last|none] [--no-verse-numbers] [--translation-name] [--name <text>] \
        [--break <entry>=<verse>[,<verse>…]]… [--join <entry>=<verse>[,<verse>…]]… \
        [--alone <entry>=<verse>[,<verse>…]]… [--color <entry>=#RRGGBB]… [--fixed-reference] [--force]
        """

    var list: String
    var output: String?
    var printDeck = false
    /// Nil takes the church's `Basic theme`.
    var theme: String?
    /// A JSON file with one saved mapping (a `StoredPreset` or a bare `SlotPreset`) for the run's
    /// language count; nil takes the built-in preset.
    var preset: String?
    /// Language 1's translation: a bundled ID, a path to an installed ProPresenter Bible, or a path
    /// to the app's own translation file.
    var translation = "russyn"
    /// Language 2's translation; nil for one language.
    var translation2: String?
    /// The translation whose numbering the list is typed in; nil takes `translation`.
    var typedIn: String?
    /// The list's mode.
    var mode = SplitMode.joinIfFits
    /// In the order given: for one entry given more than once, the last one counts.
    var entryModes: [EntryMode] = []
    var referenceMode = ReferenceMode.slide
    var showVerseNumbers = true
    /// On with `--translation-name`: each reference ends with its translation's short name (OUT-13).
    var showTranslationName = false
    /// Nil takes the list file's name.
    var name: String?
    /// `--break`, `--join` and `--alone`, in the order given.
    var breaks: [Break] = []
    /// In the order given.
    var colors: [Color] = []
    /// Off with `--fixed-reference`: every reference box keeps the layout's frame (OUT-18).
    var referenceFollowsText = true
    var force = false

    /// `arguments`: what follows `make`.
    init(_ arguments: [String]) throws(ArgumentError) {
        var lists: [String] = []
        var output: String?
        var rest = arguments[...]
        var read = MakeArguments(list: "")
        var given: Set<String> = []

        func value(of option: String) throws(ArgumentError) -> String {
            guard let value = rest.popFirst() else { throw ArgumentError("\(option) needs a value") }
            return value
        }
        /// An option that may be given once: a second translation is more likely meant for the
        /// other language, a second preset for the other language count, than a change of mind.
        func once(_ option: String) throws(ArgumentError) -> String {
            guard given.insert(option).inserted else { throw ArgumentError("\(option) is given more than once") }
            return try value(of: option)
        }

        while let argument = rest.popFirst() {
            switch argument {
            case "-o": output = try value(of: argument)
            case "--print-deck": read.printDeck = true
            case "--theme": read.theme = try value(of: argument)
            case "--preset": read.preset = try once(argument)
            case "--translation": read.translation = try once(argument)
            case "--translation2": read.translation2 = try once(argument)
            case "--typed-in": read.typedIn = try once(argument)
            case "--mode":
                let text = try value(of: argument)
                if text.contains("=") {
                    read.entryModes.append(try Self.entryMode(text))
                } else {
                    guard let mode = Self.mode(named: text) else {
                        throw ArgumentError("--mode is join, verse, lines or fill, not \(text)")
                    }
                    read.mode = mode
                }
            case "--reference":
                let mode = try value(of: argument)
                guard let referenceMode = ReferenceMode(rawValue: mode) else {
                    throw ArgumentError("--reference is slide, passage, last or none, not \(mode)")
                }
                read.referenceMode = referenceMode
            case "--no-verse-numbers": read.showVerseNumbers = false
            case "--translation-name": read.showTranslationName = true
            case "--name": read.name = try value(of: argument)
            case "--break", "--join", "--alone":
                read.breaks.append(try Self.break(try value(of: argument), option: argument))
            case "--color": read.colors.append(try Self.color(try value(of: argument)))
            case "--fixed-reference": read.referenceFollowsText = false
            case "--force": read.force = true
            case _ where argument.hasPrefix("-") && argument != "-": throw ArgumentError("unknown option \(argument)")
            default: lists.append(argument)
            }
        }

        guard !lists.isEmpty else { throw ArgumentError("no list file given") }
        guard lists.count == 1 else { throw ArgumentError("more than one list file: \(lists.joined(separator: ", "))") }
        switch (output, read.printDeck) {
        case (nil, false): throw ArgumentError("give either -o <file.pro> or --print-deck")
        case (.some, true): throw ArgumentError("give either -o <file.pro> or --print-deck, not both")
        default: break
        }
        read.list = lists[0]
        read.output = output
        self = read
    }

    private init(list: String) {
        self.list = list
    }

    /// `2=3,5` or `4=6:1`, after `--break`, `--join` or `--alone`.
    private static func `break`(_ text: String, option: String) throws(ArgumentError) -> Break {
        let error = ArgumentError("\(option) \(text): write it as <entry>=<verse>[,<verse>…], a verse as 5 or 6:1, counted from 1")
        guard let (entry, list) = entryAndValue(text) else { throw error }
        var verses: [Break.Verse] = []
        for item in list.split(separator: ",", omittingEmptySubsequences: false) {
            let numbers = item.split(separator: ":", omittingEmptySubsequences: false).map { positive($0) }
            switch numbers.count {
            case 1:
                guard let verse = numbers[0] else { throw error }
                verses.append(Break.Verse(chapter: nil, verse: verse))
            case 2:
                guard let chapter = numbers[0], let verse = numbers[1] else { throw error }
                verses.append(Break.Verse(chapter: chapter, verse: verse))
            default: throw error
            }
        }
        return Break(entry: entry, verses: verses, decision: Break.options.first { $0.key == option }!.value)
    }

    /// `3=verse`.
    private static func entryMode(_ text: String) throws(ArgumentError) -> EntryMode {
        guard let (entry, name) = entryAndValue(text), let mode = mode(named: name) else {
            throw ArgumentError("--mode \(text): write it as <entry>=join|verse|lines|fill, entries counted from 1")
        }
        return EntryMode(entry: entry, mode: mode)
    }

    private static func mode(named name: some StringProtocol) -> SplitMode? {
        modeNames.first { $0.key == name }?.value
    }

    /// `2=#3A7BD5`.
    private static func color(_ text: String) throws(ArgumentError) -> Color {
        let error = ArgumentError("--color \(text): write it as <entry>=#RRGGBB, entries counted from 1")
        guard let (entry, hex) = entryAndValue(text), hex.count == 7, hex.hasPrefix("#"),
              hex.dropFirst().allSatisfy(\.isHexDigit), let value = Int(hex.dropFirst(), radix: 16)
        else { throw error }
        func channel(_ shift: Int) -> Double { Double((value >> shift) & 0xFF) / 255 }
        return Color(entry: entry, color: RGBAColor(red: channel(16), green: channel(8), blue: channel(0), alpha: 1))
    }

    /// `<entry>=<value>`, the entry from 1.
    private static func entryAndValue(_ text: String) -> (Int, Substring)? {
        let parts = text.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, let entry = positive(parts[0]) else { return nil }
        return (entry, parts[1])
    }

    /// A whole number from 1, digits only.
    private static func positive(_ text: Substring) -> Int? {
        guard !text.isEmpty, text.allSatisfy({ $0.isASCII && $0.isNumber }), let number = Int(text), number >= 1 else { return nil }
        return number
    }
}
