/// The highest chapter and verse numbers a translation from outside the app may give (150
/// chapters in Psalms and 176 verses in Psalm 119 are the largest real ones), so a damaged or
/// hostile file can't make a reader build a huge chapter.
enum NumberCaps {
    static let chapter = 200
    static let verse = 300
}
