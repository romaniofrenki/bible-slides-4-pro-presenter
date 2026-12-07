/// Everything that decides how text sits in a box (TH-2).
public struct BoxStyle: Equatable, Sendable {
    public enum Alignment: Equatable, Sendable {
        case left, center, right, justified
    }

    public enum VerticalAlignment: Equatable, Sendable {
        case top, middle, bottom
    }

    /// How the box changes the letters it draws. The stored text keeps its own case.
    public enum Capitalization: Equatable, Sendable {
        case none, allCaps, smallCaps, titleCase, startCase
    }

    public struct Margins: Equatable, Sendable {
        public var top: Double
        public var left: Double
        public var bottom: Double
        public var right: Double

        public static let zero = Margins(top: 0, left: 0, bottom: 0, right: 0)

        public init(top: Double, left: Double, bottom: Double, right: Double) {
            self.top = top
            self.left = left
            self.bottom = bottom
            self.right = right
        }
    }

    public var fontName: String
    /// In points.
    public var fontSize: Double
    public var textColor: RGBAColor
    public var alignment: Alignment
    public var verticalAlignment: VerticalAlignment
    public var margins: Margins
    public var lineHeightMultiple: Double
    public var lineSpacing: Double
    public var paragraphSpacingBefore: Double
    public var paragraphSpacingAfter: Double
    public var kerning: Double
    /// The paragraph's default tab interval, in points. The RTF writer needs it (`\deftab`).
    public var defaultTabInterval: Double
    public var capitalization: Capitalization
    /// True when the box scales its text (any scale behavior other than none).
    public var shrinksTextToFit: Bool

    public init(
        fontName: String,
        fontSize: Double,
        textColor: RGBAColor = RGBAColor(red: 1, green: 1, blue: 1, alpha: 1),
        alignment: Alignment = .left,
        verticalAlignment: VerticalAlignment = .top,
        margins: Margins = .zero,
        lineHeightMultiple: Double = 1,
        lineSpacing: Double = 0,
        paragraphSpacingBefore: Double = 0,
        paragraphSpacingAfter: Double = 0,
        kerning: Double = 0,
        defaultTabInterval: Double = 0,
        capitalization: Capitalization = .none,
        shrinksTextToFit: Bool = false
    ) {
        self.fontName = fontName
        self.fontSize = fontSize
        self.textColor = textColor
        self.alignment = alignment
        self.verticalAlignment = verticalAlignment
        self.margins = margins
        self.lineHeightMultiple = lineHeightMultiple
        self.lineSpacing = lineSpacing
        self.paragraphSpacingBefore = paragraphSpacingBefore
        self.paragraphSpacingAfter = paragraphSpacingAfter
        self.kerning = kerning
        self.defaultTabInterval = defaultTabInterval
        self.capitalization = capitalization
        self.shrinksTextToFit = shrinksTextToFit
    }
}
