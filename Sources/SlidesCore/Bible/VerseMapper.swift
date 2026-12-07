/// Why two numberings can't be mapped.
public enum NumberingError: Error, Equatable {
    /// The schemes differ and this one has no table.
    case noTable(scheme: String)
    /// A table's pair or an edition's correction that can't be read; carries the text.
    case badEntry(String)
}

/// Maps a verse from one translation's numbering to another's: the edition's corrections of the
/// first (edition → scheme), its scheme's table (scheme → the common numbering), the other
/// scheme's table back (common → scheme) and the other edition's corrections back (scheme →
/// edition). Verse counts and whether a verse exists are never its business: a mapped verse the
/// target translation lacks is the caller's to drop.
public struct VerseMapper: Sendable {
    private enum Step: Sendable {
        case out(Pairing)
        case back(Pairing)

        func callAsFunction(_ location: VerseLocation) -> [VerseLocation] {
            switch self {
            case .out(let pairing): pairing.out(location)
            case .back(let pairing): pairing.back(location)
            }
        }
    }

    private let steps: [Step]

    /// With the bundled tables. Equal numberings need no table (every verse maps to itself);
    /// equal schemes with different corrections need none either.
    public init(from: Numbering, to: Numbering) throws(NumberingError) {
        try self.init(from: from, to: to, tables: [from.scheme, to.scheme].compactMap(NumberingTable.bundled))
    }

    /// For tests and later sources: the tables to use.
    public init(from: Numbering, to: Numbering, tables: [NumberingTable]) throws(NumberingError) {
        guard from != to else {
            steps = []
            return
        }
        var steps = [Step.out(try Pairing(corrections: from.corrections))]
        if from.scheme != to.scheme {
            func table(_ scheme: String) throws(NumberingError) -> NumberingTable {
                guard let table = tables.first(where: { $0.scheme == scheme }) else { throw .noTable(scheme: scheme) }
                return table
            }
            let (out, back) = (try table(from.scheme), try table(to.scheme))
            steps += [.out(try Pairing(table: out)), .back(try Pairing(table: back))]
        }
        steps.append(.back(try Pairing(corrections: to.corrections)))
        self.steps = steps
    }

    /// The verse's locations in the other numbering, in order, each once: none, one or several.
    public func map(_ location: VerseLocation) -> [VerseLocation] {
        let mapped = steps.reduce([location]) { locations, step in locations.flatMap { step($0) } }
        return Set(mapped).sorted()
    }
}

/// Pairs between a listed side and a plain side: a table (scheme → common) or an edition's
/// corrections (edition → scheme). The one rule, used in both directions:
/// - out (listed → plain): a listed verse goes to every verse it is listed for (none for a pair
///   without targets); any other verse keeps its number;
/// - back (plain → listed): a verse goes to every listed verse listed for it, and also keeps its
///   number unless that number is itself a listed verse (which then stands for something else).
///
/// A from-range and a single target range of the same length pair verse by verse; anything else
/// pairs every verse of one with all of the other. Entries that overlap add up.
private struct Pairing: Sendable {
    private var targets: [VerseLocation: [VerseLocation]] = [:]
    private var sources: [VerseLocation: [VerseLocation]] = [:]

    init(table: NumberingTable) throws(NumberingError) {
        for pair in table.pairs {
            var to: [VerseRange] = []
            for target in pair.to {
                guard let range = VerseRange(target) else { throw .badEntry(target) }
                to.append(range)
            }
            try add(pair.from, to)
        }
    }

    init(corrections: [Numbering.Correction]) throws(NumberingError) {
        for correction in corrections {
            var to: [VerseRange] = []
            if let target = correction.to {
                guard let ranges = VerseRange.list(target) else { throw .badEntry(target) }
                to = ranges
            }
            try add(correction.from, to)
        }
    }

    private mutating func add(_ from: String, _ to: [VerseRange]) throws(NumberingError) {
        guard let range = VerseRange(from) else { throw .badEntry(from) }
        let listed = range.locations
        let plain = to.flatMap(\.locations)
        let oneForOne = to.count == 1 && plain.count == listed.count
        for (index, location) in listed.enumerated() {
            let paired = oneForOne ? [plain[index]] : plain
            targets[location, default: []] += paired
            for target in paired { sources[target, default: []].append(location) }
        }
    }

    func out(_ location: VerseLocation) -> [VerseLocation] { targets[location] ?? [location] }

    func back(_ location: VerseLocation) -> [VerseLocation] {
        (sources[location] ?? []) + (targets[location] == nil ? [location] : [])
    }
}
