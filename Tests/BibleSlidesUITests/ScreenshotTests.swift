import AppKit
import BibleSlidesUI
import Foundation
import ProPresenterFixtures
import TestSupport
import Testing

/// The pictures of the app's own screens: the built `BibleSlides` run with `--screenshots`, and
/// what it wrote checked picture by picture. Also the check itself, on made-up pictures, so a
/// blank pane or a picture of the wrong size can't pass.
@Suite("screenshots")
struct ScreenshotTests {
    /// Each picture the walk writes, and the regions it must name, each holding drawn content.
    /// The workspace's pictures name each row of the sample list (four entries), each group it
    /// gives (two: the passage and the psalm) with its header, and the first slides, so a list
    /// or a preview that drew nothing fails; a slide's region is its picture alone, so a slide
    /// left black fails too.
    static let pictures: [String: [String]] = {
        let rows = (1...4).map { "review.row.\($0)" }
        let groups = (1...2).flatMap { ["preview.group.\($0)", "preview.header.\($0)", "preview.slide.\($0)"] }
        let preview = ["preview.grid", "preview.status"] + groups
        // E13-T05: the right column's selected slide, over the Inspector.
        let column = ["inspector", "inspector.preview", "inspector.preview.slide", "inspector.preview.fit"]
        let workspace = ["toolbar", "review", "preview"] + rows + preview
        // The psalm and the cut verse: two groups, the cut verse's slides 2 to 4.
        let twoLanguages = ["toolbar", "review", "preview", "review.row.1", "review.row.2"] + preview
            + (3...4).map { "preview.slide.\($0)" }
        let large = ["toolbar", "review", "preview", "review.row.1", "review.row.2", "preview.large", "preview.status"]
        let nothingPlanned = ["toolbar", "review", "preview", "problem"] + rows
        let paste = ["toolbar", "paste", "paste.text", "paste.settings", "paste.read"]
        // The sheet's parts, and the sample list's two entries left out as its items.
        let sheet = ["export", "export.name", "export.folder", "export.summary", "export.version", "export.buttons"]
        let export = sheet + ["export.look", "export.item.1", "export.item.2"]
        // The list without its two entries that need attention: nothing holds `Save`. The toolbar
        // isn't checked: with the sheet open and no count every item in it is off, faint within
        // the check's tolerance, so it passed only when the window happened to be key. What the
        // picture is for is checked instead: the two rows, the preview's grid, footer, both
        // groups with their headers and first slides, and every part of the sheet.
        let clean = ["review", "preview", "review.row.1", "review.row.2"] + preview + sheet
        // The Review list: five rows, each kind of row, and the add field.
        let review = ["toolbar", "review", "preview", "review.add", "review.add.button"] + (1...5).map { "review.row.\($0)" }
        // E07-T08: the theme sheet's parts; the sample slide, or why there is none.
        let theme = ["review", "preview", "theme", "theme.file", "theme.languages", "theme.preset", "theme.layout",
                     "theme.slot.1", "theme.slot.2", "theme.picture", "theme.sample", "theme.buttons"]
        let twoLanguageTheme = theme + ["theme.slot.3", "theme.slot.4"]
        // E06-T04: the builder along the bottom, its line and its three columns, under the list.
        let builder = ["toolbar", "review", "preview", "builder", "builder.line", "builder.books", "builder.chapters",
                       "builder.verses", "review.row.1"]
        // E07-T01: the slide shown large with a mark, the cursor, a pin set by hand and one that
        // changes nothing, and the keys' line; the grid with the join handle before slide 2.
        let breaksRows = ["toolbar", "review", "preview", "review.row.1", "review.row.2"]
        let breaksLarge = breaksRows + ["preview.large", "preview.status", "preview.large.mark.1", "preview.large.cursor",
                                        "preview.large.pin.1", "preview.large.pin.2", "preview.large.keys"]
        let breaksGrid = breaksRows + ["preview.grid", "preview.status", "preview.header.1", "preview.group.1",
                                       "preview.slide.1", "preview.slide.2", "preview.join.2"]
        // E08-T03: the Translations sheet over the workspace. The list, its sections and buttons.
        let translations = ["review", "preview", "translations", "translations.list", "translations.buttons",
                            "translations.import", "translations.folders"]
        let step = ["review", "preview", "translations", "translations.step", "translations.step.summary",
                    "translations.step.id", "translations.step.form", "translations.step.buttons"]
        // E09-T04: the list's group (one entry) with its first slides.
        let fill = ["toolbar", "review", "preview", "review.row.1", "preview.grid", "preview.status", "preview.group.1",
                    "preview.header.1", "preview.slide.1", "preview.slide.2"]
        var all: [String: [String]] = [
            // No Bible in ProPresenter's folder: the folder and its empty text; nothing imported.
            "53-translations-empty": translations + ["translations.empty"],
            // A Bible the app can read: its row with the numbering pop-up.
            "50-translations-readable": translations + ["translations.row.propresenter:readable"],
            // The newer format: the warning in place of the numbering.
            "51-translations-newer-format": translations + ["translations.row.propresenter:newer"],
            // Loaded for language 2: its notes under its row.
            "52-translations-notes": translations + ["translations.row.propresenter:notes"],
            // A file that can be read: the import step with its proposal.
            "54-translations-import-step": step,
            // An ID the bundled translation has: `Add` is off, and the line says why.
            "55-translations-import-id-used": step + ["translations.step.problem"],
            // A file that can't be read: one sentence under `Import…`.
            "56-translations-import-refused": translations + ["translations.refusal"],
            // The imported translation kept, chosen for language 2: its row selected, the pickers beside the sheet.
            "57-translations-imported": translations + ["inspector", "translations.row.made-up-import"],
        ]
        // E11-T04: the sheet scrolled to its `Online` group over the walk's made-up service: the
        // key row and the state line; with the key's translations, the chosen one's row (its
        // notice) and the Cyrillic one's.
        let online = ["review", "preview", "translations", "translations.list", "translations.buttons",
                      "translations.online.madeup.key", "translations.online.madeup.state"]
        let ready = online + ["translations.row.madeup:1", "translations.row.madeup:2"]
        all["70-translations-online-no-key"] = online
        all["71-translations-online-typing"] = online
        all["72-translations-online-checking"] = online
        all["73-translations-online"] = ready
        all["74-translations-online-bad-key"] = online
        all["75-translations-online-offline"] = online
        // E12-T02: the built-in key alone: its note under the key row.
        all["77-translations-online-built-in-key"] = online + ["translations.online.madeup.note"]
        // E08 gate: a chosen Bible that can't be loaded: the problem bar over the one-language
        // preview; and the Export sheet with its first item saying the file holds language 1 only.
        all["59-translation-cant-load"] = workspace + ["problem"]
        all["59b-export-one-language"] = clean + ["export.look", "export.item.1"]
        // E11-T06: the Export sheet over a made-up online translation with a made-up notice: the
        // sentence that the file ends with the copyright notice.
        all["12f-export-copyright"] = clean + ["export.copyright"]
        all["73-translations-online-smallest"] = ready
        // Two notices under the list at the smallest window: the failure of `Remove` and the file refused.
        all["76-translations-online-notices-smallest"] = online + ["translations.refusal", "translations.failure"]
        let translationsSheet = all
        return translationsSheet.merging([
            "01-paste-empty": paste,
            "02-paste-text": paste,
            // KJV as language 2: it numbers verses differently, so the typed-in choice shows.
            "02b-paste-two-languages": paste,
            "02c-paste-inspector": paste + ["inspector"],
            // The smallest window: the guard against the settings row's layout loop.
            "02c-paste-inspector-smallest": paste + ["inspector"],
            "07-paste-file-refused": paste + ["paste.notice"],
            "03-workspace": workspace,
            "04-workspace-inspector": workspace + column,
            "05-nothing-planned": nothingPlanned,
            "06-paste-no-theme": paste + ["problem"],
            // The sample list again, the psalm's second slide selected.
            "08-preview-one-language": workspace,
            "09-preview-two-languages": twoLanguages,
            // E08-T04: the same list with the translation's name after each reference, both languages.
            "58-preview-translation-name": twoLanguages,
            // At 1000 × 700 beside the inspector: one thumbnail a row, the first group in view.
            "09-preview-two-languages-inspector-smallest": column + ["toolbar", "review", "preview", "review.row.1",
                                                            "review.row.2", "preview.grid", "preview.status",
                                                            "preview.header.1", "preview.group.1", "preview.slide.1"],
            // The psalm's verses joined: one slide that overflows.
            // The third group is the made-up verse that fits only just.
            "10-preview-marks": workspace + ["preview.group.3"],
            // E13-T05: the psalm's slide that overflows, selected, in the right column.
            "10b-preview-marks-inspector": workspace + ["preview.group.3"] + column,
            "11-preview-large": large,
            // E06-T06: the Export sheet over the workspace, drawn from its own window.
            "12-export": clean,
            // The two entries left out and the psalm's overflowing slide.
            "12b-export-items": workspace + export + ["export.item.3"],
            "12c-export-failure": workspace + export + ["export.failure"],
            "12d-export-replace": workspace + ["export", "export.buttons"],
            "12e-export-many-smallest": ["toolbar", "review", "preview", "export", "export.look", "export.item.1",
                                         "export.hold", "export.buttons"],
            "13-export-refused": workspace + export + ["export.refusal", "export.hold"],
            "13-export-refused-smallest": workspace + export + ["export.refusal", "export.hold"],
            "14-export-saved": workspace + ["export", "export.file", "export.buttons"],
            // A read row, one not found, an ambiguous book with its candidates (selected), a verse
            // past its chapter's end, and a row with a slide that overflows.
            "15-review-states": review,
            // E12-T01: the toolbar at the smallest window, `Undo` and `Redo` in it: the count and
            // `Next Issue` still fit.
            "15-review-states-smallest": review + ["toolbar.issues"],
            // The densest state beside the inspector at the smallest window.
            "15-review-states-inspector-smallest": review + ["inspector", "inspector.preview", "inspector.preview.empty"],
            // The third row edited in place.
            "16-review-editing": review,
            // Every entry removed: the list's empty text, the add field.
            "17-review-empty": ["toolbar", "review", "preview", "review.add", "review.add.button"],
            // A misspelled book (IN-5): its suggestions as numbered candidates (row 2 selected), and
            // a row with none.
            "39-review-suggestions": ["toolbar", "review", "preview", "review.add", "review.row.1", "review.row.2",
                                      "review.row.3"],
            // E07-T03: the first entry moved down two places and still selected; the rows' dots in
            // their new colors (the psalm's own purple moved with it).
            "40-review-moved": ["toolbar", "review", "preview", "review.add", "review.row.1", "review.row.2",
                                "review.row.3", "review.row.4"],
            // The densest rows at the column's 256 pt, two languages: the reading under a row,
            // 12 slides with marks, a cut verse, five candidates, a forced overflow.
            // E09-T05: two languages numbered differently, so the `Typed in` line is under the field.
            "15b-review-dense": review + ["review.add.typedIn"],
            // The same with the add field holding a reference.
            "16b-review-adding": review + ["review.add.typedIn"],
            "16c-review-adding-smallest": review + ["review.add.typedIn"],
            // E07-T08: the built-in preset, a guess for two languages, and a slot missing.
            "30-theme-built-in": theme,
            "31-theme-guessed": twoLanguageTheme,
            "32-theme-slot-missing": twoLanguageTheme + ["theme.hold"],
            "32-theme-slot-missing-smallest": twoLanguageTheme + ["theme.hold"],
            "32b-theme-not-a-theme": twoLanguageTheme + ["theme.problem"],
            "32c-theme-dense-smallest": twoLanguageTheme + ["theme.hold", "theme.notes"],
            "32d-theme-name": ["theme", "theme.name", "theme.name.problem"],
            "32e-theme-delete": ["theme", "theme.buttons"],
            "32f-theme-file-gone": ["theme", "theme.file", "theme.buttons"],
            "32g-theme-long-names": theme,
            // `ин` typed into the add field: the books beginning with it, John chosen, its chapters.
            "18-builder-filter": builder + ["review.add"],
            // A chapter chosen by a click: its verses.
            "19-builder-chapter": builder + ["review.add"],
            // A range picked by two clicks, lit in the verse grid.
            "20-builder-range": builder + ["review.add"],
            // An entry being fixed with the builder open, at the smallest window too.
            "21-builder-fixing": builder,
            "21-builder-fixing-smallest": builder,
            "33-breaks-large": breaksLarge,
            "33-breaks-large-smallest": breaksLarge,
            "34-breaks-grid": breaksGrid,
            // The cut verse's part shown large: the note says the box cut it.
            "35-breaks-cut-verse": large + ["preview.large.note", "preview.large.keys"],
            // E07-T04: a whole chapter typed, the grid lit; a range clicked into the next chapter.
            "36-builder-whole-chapter": builder + ["review.add"],
            "37-builder-across-chapters": builder + ["review.add"],
            // E07-T02: an entry selected with a mode of its own: its section of the inspector (the
            // mode, the color, `Clear Breaks`), and its row, which says so.
            "38-inspector-entry": breaksRows + column + ["inspector.entry", "inspector.entry.color",
                                                "inspector.entry.breaks", "preview.grid", "preview.status"],
            // The list's own `Splitting` set to the longest choice, in the inspector.
            "38b-inspector-list-mode": breaksRows + ["inspector", "inspector.entry", "preview.grid", "preview.status"],
            // E09-T04: fill slides (SPL-8). One language: a slide that begins with a rest, selected; the
            // same slide large, with the note that a verse is cut to fill the slides; two languages.
            "60-preview-fill": fill,
            "60b-preview-fill-two-languages": fill,
            // E13-T01: the mockup's list at the mockup's window, 1400 × 860, to compare side by side:
            // five rows, `Нечто 1:1` giving no slides, the first two groups and their first slides,
            // and the inspector beside them. E13-T02: the amber issue capsule in the toolbar's middle;
            // E13-T04: `Нечто 1:1`'s no-slides strip in the grid.
            "80-new-look": ["toolbar", "toolbar.issues", "review", "preview", "preview.strip.1"] + column
                + (1...5).map { "review.row.\($0)" } + preview,
            "61-breaks-fill-large": ["toolbar", "review", "preview", "review.row.1", "preview.large", "preview.status",
                                     "preview.large.note", "preview.large.cursor", "preview.large.keys"],
        ]) { first, _ in first }
    }()

    /// The window's size in points: the default, the smallest for the pictures at it, and the
    /// mockup's for `80-new-look`.
    static func size(of picture: String) -> [Double] {
        if picture == "80-new-look" { return [1400, 860] }
        return picture.hasSuffix("-smallest") ? [1000, 700] : [1280, 800]
    }

    struct KeptFolderError: Error, CustomStringConvertible {
        let description: String
    }

    /// The folder `BIBLE_SLIDES_PICTURES` names, or nil when it is not set. Only an absolute path
    /// is taken: a relative one would land wherever the test happens to run.
    static func keptFolder(_ value: String?) throws -> URL? {
        guard let value, !value.isEmpty else { return nil }
        guard value.hasPrefix("/") else {
            throw KeptFolderError(description: "BIBLE_SLIDES_PICTURES must be an absolute path, not \"\(value)\"")
        }
        return URL(fileURLWithPath: value, isDirectory: true)
    }

    /// Makes the folder if it is missing and removes only the files the walk itself writes; the
    /// folder, and anything else in it, is never deleted.
    static func clearOldPictures(in folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in pictures.keys {
            for file in ["\(name).png", "\(name).regions.json"] {
                try? FileManager.default.removeItem(at: folder.appendingPathComponent(file))
            }
        }
    }

    @Test func aRelativePicturesFolderIsRefused() {
        #expect(throws: KeptFolderError.self) { try Self.keptFolder("shots") }
        #expect(throws: KeptFolderError.self) { try Self.keptFolder("../Documents") }
    }

    @Test func anAbsoluteOrUnsetPicturesFolderIsTaken() throws {
        #expect(try Self.keptFolder(nil) == nil)
        #expect(try Self.keptFolder("") == nil)
        #expect(try Self.keptFolder("/some/folder")?.path == "/some/folder")
    }

    @Test func clearingOldPicturesKeepsTheFolderAndWhatElseIsInIt() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("BibleSlidesKept-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let other = folder.appendingPathComponent("notes.txt")
        try Data("mine".utf8).write(to: other)
        let name = try #require(Self.pictures.keys.sorted().first)
        let stale = folder.appendingPathComponent("\(name).png")
        try Data("old".utf8).write(to: stale)

        try Self.clearOldPictures(in: folder)
        #expect(FileManager.default.fileExists(atPath: other.path), "a file the walk does not write stays")
        #expect(!FileManager.default.fileExists(atPath: stale.path), "a picture the walk writes is cleared")

        let missing = folder.appendingPathComponent("new/shots", isDirectory: true)
        try Self.clearOldPictures(in: missing)
        #expect(FileManager.default.fileExists(atPath: missing.path), "a missing folder is made")
    }

    @Test(.timeLimit(.minutes(5)))
    func theAppWritesAPictureOfEachScreenAndQuits() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("BibleSlidesShots-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let theme = folder.appendingPathComponent("theme/Basic theme/Theme")
        try FileManager.default.createDirectory(at: theme.deletingLastPathComponent(), withIntermediateDirectories: true)
        try BasicThemeFixture.data().write(to: theme)
        // `BIBLE_SLIDES_PICTURES=<absolute folder>` keeps the pictures there, to look at them.
        let kept = try Self.keptFolder(ProcessInfo.processInfo.environment["BIBLE_SLIDES_PICTURES"])
        let shots = kept ?? folder.appendingPathComponent("shots", isDirectory: true)
        if let kept { try Self.clearOldPictures(in: kept) }
        let bibles = folder.appendingPathComponent("bibles", isDirectory: true)
        try Self.writeMadeUpBibles(to: bibles)

        // E12-T03: the walk runs on a Mac in use, so nothing of it may show or take the keyboard:
        // the window server is asked every 50 ms what of the app's windows a person could see.
        var sightings: [ShownWindows.Sighting] = []
        var wasActive = false
        let status = try Self.run(["--screenshots", shots.path, "--theme", theme.path, "--bibles", bibles.path],
                                  log: folder.appendingPathComponent("log.txt"), timeout: 240) { pid in
            if sightings.count < 5 { sightings += ShownWindows.sightings(of: pid) }
            wasActive = wasActive || NSRunningApplication(processIdentifier: pid)?.isActive == true
        }
        #expect(status == 0)
        #expect(sightings.isEmpty, "the walk's windows showed: \(sightings.prefix(5))")
        #expect(!wasActive, "the walk became the foreground app")

        let written = Set(try FileManager.default.contentsOfDirectory(atPath: shots.path))
        let expected = Set(Self.pictures.keys.flatMap { ["\($0).png", "\($0).regions.json"] })
        #expect(written == expected, "the folder holds only the pictures and their regions")

        for (name, regionNames) in Self.pictures.sorted(by: { $0.key < $1.key }) {
            let regions = try JSONDecoder().decode(
                RegionFile.self, from: Data(contentsOf: shots.appendingPathComponent("\(name).regions.json")))
            let picture = try Picture(png: Data(contentsOf: shots.appendingPathComponent("\(name).png")))
            #expect(regions.size == Self.size(of: name), "\(name): the window's size")
            // Whatever screen the window is on (a Mac may have a 1x and a 2x screen).
            #expect(regions.scale == 2, "\(name): drawn at scale 2")
            // Never a `Picture` in an expectation: on a failure Swift Testing describes every value
            // in it, and describing a whole pixel buffer takes so long the run seems to hang.
            let (width, height) = (picture.width, picture.height)
            #expect(width == Int(regions.size[0] * regions.scale), "\(name)")
            #expect(height == Int(regions.size[1] * regions.scale), "\(name)")
            // E13-T01: dark always, whatever the system's appearance.
            let dark = picture.isDark
            #expect(dark, "\(name): not drawn in the dark appearance")
            for region in regionNames {
                // At least 10 points each way, which one line of text is; whether it holds drawn
                // content is looked at pixel by pixel.
                let frame = try #require(regions.points(of: region), "\(name): no region \(region)")
                #expect(frame.width >= 10 && frame.height >= 10, "\(name): \(region) is \(frame) points")
                let rect = try #require(regions.pixels(of: region))
                let flat = picture.isFlat(in: rect)
                #expect(flat == false, "\(name): \(region) is one flat color")
            }
            for (region, least) in Self.minimumWidths[name] ?? [:] {
                let frame = try #require(regions.points(of: region), "\(name): no region \(region)")
                #expect(frame.width >= least, "\(name): \(region) is \(frame.width) points wide, under \(least)")
            }
        }
    }

    /// Regions that must be at least so wide (points): Paste's settings row at its first showing,
    /// where its pop-ups once took a narrow size, their choice cut to a letter (E13-T06). Full
    /// width, `Language 1`, `Language 2` and `Verses per slide` take about 770 at 1280.
    static let minimumWidths: [String: [String: Double]] = [
        "01-paste-empty": ["paste.settings": 600],
        "02-paste-text": ["paste.settings": 600],
    ]

    /// The made-up ProPresenter Bibles the Translations sheet's pictures show (`ScreenshotWalk.madeUpBibles`):
    /// one that can be read, one in the newer format, one whose chapter 0 and missing chapters are
    /// notes, and one that lists as available and holds no verses (it can't be loaded).
    static func writeMadeUpBibles(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let texts = (1...20).map { "Made-up text 3:\($0)" }
        var readable = RVBibleFixture(books: [.init(43, "Made-up John", [.init(3, texts: texts)])])
        readable.metadata = ("Made-up Readable", "MUR")
        try readable.data().write(to: folder.appendingPathComponent("readable.rvbible"))
        var empty = RVBibleFixture(books: [.init(43, "Made-up John", [.init(1, [] as [(Int, String?)])])])
        empty.metadata = ("Made-up Empty", "MUE")
        try empty.data().write(to: folder.appendingPathComponent("empty.rvbible"))
        var notes = RVBibleFixture(books: [.init(43, "Made-up John", [.init(0, [(0, "\n")]), .init(3, texts: texts)])])
        notes.metadata = ("Made-up Notes", "MUN")
        try notes.data().write(to: folder.appendingPathComponent("notes.rvbible"))
        let metadata = "<?xml version=\"1.0\"?><DBLMetadata><identification><name>Made-up Newer</name></identification></DBLMetadata>"
        try ZipWriter([ZipWriter.Member("metadata.xml", Data(metadata.utf8)),
                       ZipWriter.Member("release/USX_1/GEN.usx", Data("<usx/>".utf8))]).data()
            .write(to: folder.appendingPathComponent("newer.rvbible"))
    }

    /// `BIBLE_SLIDES_MADE_UP_BIBLES=<absolute folder>`: writes the made-up Bibles there and does
    /// nothing else. Scripts/check-app.sh runs it to give the app's walk its `--bibles` folder.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["BIBLE_SLIDES_MADE_UP_BIBLES"] != nil,
                   "Scripts/check-app.sh: writes the made-up Bibles where it asks"))
    func writeTheMadeUpBiblesWhereAsked() throws {
        let folder = try #require(try Self.keptFolder(ProcessInfo.processInfo.environment["BIBLE_SLIDES_MADE_UP_BIBLES"]))
        try Self.writeMadeUpBibles(to: folder)
        for name in ["readable", "newer", "notes", "empty"] {
            #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(name + ".rvbible").path))
        }
    }

    // MARK: - The check itself

    @Test func aFlatRegionIsFlatAndOneWithAMarkIsNot() {
        let white: [UInt8] = [255, 255, 255, 255]
        let picture = Picture(width: 100, height: 60, color: white, marks: [
            (CGRect(x: 60, y: 10, width: 1, height: 8), [0, 0, 0, 255]),
            (CGRect(x: 10, y: 40, width: 20, height: 10), [245, 245, 245, 255]),
        ])
        let flat = [CGRect(x: 0, y: 0, width: 50, height: 30), CGRect(x: 50, y: 0, width: 50, height: 30),
                    CGRect(x: 0, y: 30, width: 50, height: 30), CGRect(x: 200, y: 200, width: 10, height: 10)]
            .map { picture.isFlat(in: $0) }
        #expect(flat[0])
        #expect(flat[1] == false, "a one-pixel line counts")
        #expect(flat[2], "a slight shade doesn't")
        #expect(flat[3], "outside the picture")
    }

    @Test func aLightPictureIsNotDarkAndANearBlackOneWithLightTextIs() {
        // E13-T01: the window is dark whatever the system's appearance.
        let light = Picture(width: 100, height: 60, color: [236, 236, 236, 255],
                            marks: [(CGRect(x: 0, y: 0, width: 30, height: 60), [18, 18, 20, 255])])
        let dark = Picture(width: 100, height: 60, color: [18, 18, 20, 255],
                           marks: [(CGRect(x: 10, y: 10, width: 30, height: 20), [242, 242, 244, 255])])
        #expect(light.isDark == false)
        #expect(dark.isDark)
    }

    @Test func onlyTheAppsWindowsThatShowOnAScreenAreSightings() {
        let pid: pid_t = 4242
        func window(_ number: Int, pid: pid_t = 4242, x: Double, alpha: Double = 1, onscreen: Bool = true) -> [String: Any] {
            [kCGWindowNumber as String: number, kCGWindowOwnerPID as String: pid, kCGWindowAlpha as String: alpha,
             kCGWindowIsOnscreen as String: onscreen,
             kCGWindowBounds as String: CGRect(x: x, y: 100, width: 1280, height: 800).dictionaryRepresentation]
        }
        let screens = [CGRect(x: 0, y: 0, width: 1800, height: 1169), CGRect(x: -1920, y: -200, width: 1920, height: 1080)]
        let list = [
            window(1, x: 200),                     // on the first screen
            window(2, x: -1000),                   // across both
            window(3, x: 200, alpha: 0),           // fully transparent
            window(4, x: 200, onscreen: false),    // ordered out
            window(5, x: 1900),                    // beyond every screen
            window(6, pid: 7, x: 200),             // another app's
        ]
        let sightings = ShownWindows.sightings(in: list, of: pid, screens: screens)
        #expect(sightings.map(\.window) == [1, 2])
        #expect(sightings.first?.frame == CGRect(x: 200, y: 100, width: 1280, height: 800))
    }

    @Test func aRegionFileGivesItsRegionsInPixels() throws {
        let json = #"{"size": [1280, 800], "scale": 2, "regions": {"review": [0, 52, 360, 748]}}"#
        let file = try JSONDecoder().decode(RegionFile.self, from: Data(json.utf8))
        #expect(file.points(of: "review") == CGRect(x: 0, y: 52, width: 360, height: 748))
        #expect(file.pixels(of: "review") == CGRect(x: 0, y: 104, width: 720, height: 1496))
        #expect(file.points(of: "preview") == nil)
        #expect(file.pixels(of: "preview") == nil)
    }

    // MARK: - Running the app

    /// Runs the built app with `arguments`, its output going to `log` (a file: the system's own
    /// messages can be more than a pipe holds), calling `watch` with its process every 50 ms while
    /// it runs, and returns its exit status; fails after `timeout` seconds.
    private static func run(_ arguments: [String], log: URL, timeout: TimeInterval,
                            watch: (pid_t) -> Void) throws -> Int32 {
        FileManager.default.createFile(atPath: log.path, contents: nil)
        let output = try FileHandle(forWritingTo: log)
        defer { try? output.close() }
        let process = Process()
        process.executableURL = try binary()
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = output
        let ended = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in ended.signal() }
        try process.run()
        let deadline = Date(timeIntervalSinceNow: timeout)
        while ended.wait(timeout: .now() + .milliseconds(50)) == .timedOut {
            guard Date() < deadline else {
                process.terminate()
                Issue.record("the app didn't quit within \(Int(timeout)) s")
                return -1
            }
            watch(process.processIdentifier)
        }
        if process.terminationStatus != 0 {
            Issue.record("the app said: \((try? String(contentsOf: log, encoding: .utf8)) ?? "")")
        }
        return process.terminationStatus
    }

    /// `BibleSlides` next to this test bundle in the build's products folder: the test target
    /// depends on it, so it is built first.
    private static func binary() throws -> URL {
        var info = Dl_info()
        guard dladdr(#dsohandle, &info) != 0, let path = info.dli_fname else {
            throw CocoaError(.fileNoSuchFile)
        }
        var folder = URL(fileURLWithPath: String(cString: path)).deletingLastPathComponent()
        while folder.pathExtension != "xctest", folder.path != "/" {
            folder = folder.deletingLastPathComponent()
        }
        let binary = folder.deletingLastPathComponent().appendingPathComponent("BibleSlides")
        try #require(FileManager.default.isExecutableFile(atPath: binary.path), "no built BibleSlides at \(binary.path)")
        return binary
    }
}
