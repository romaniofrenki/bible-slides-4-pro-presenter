import SlidesCore

/// The cleaner sets of the sources from outside the app: a set belongs to one source, so the RST's
/// quote rule never touches another Bible's apostrophes. A Bible not yet compared gets the base set.
extension TextCleaner {
    /// Every installed Bible: the `^^` marks go, whitespace is collapsed (the installed KJ21 ends
    /// each verse with a line break).
    public static let proPresenter = TextCleaner(rules: [.removeTitleMarks, .collapseWhitespace], fixes: [])

    /// ProPresenter's RST: the base set plus its ASCII stand-ins, `--` for a dash and `` ` ``…`'` for
    /// quotation marks. The added-word brackets `[…]` stay.
    public static let proPresenterRST = TextCleaner(
        rules: [.removeTitleMarks, .doubleHyphenIsDash, .asciiQuotesAreCurly, .collapseWhitespace], fixes: []
    )

    /// A USFM archive you supply: whitespace only. eBible's Synodal set is that file's, not every
    /// eBible file's, so nothing else is converted.
    public static let importedUSFM = TextCleaner(rules: [.collapseWhitespace], fixes: [])

    /// The RST's set for a file whose abbreviation is exactly `RST` and whose `ZBIBLE_LANGUAGE` is
    /// exactly `Russian`; the base set for any other.
    public static func forInstalledBible(abbreviation: String, language: String) -> TextCleaner {
        abbreviation == "RST" && language == "Russian" ? proPresenterRST : proPresenter
    }
}
