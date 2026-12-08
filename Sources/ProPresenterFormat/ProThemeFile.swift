import Foundation
import ProPresenterSchema
import SlidesCore
import SwiftProtobuf

/// A ProPresenter theme file (`rv.data.Template.Document`), decoded.
///
/// `theme` is what the app works with. The decoded document stays inside the module,
/// because the writer copies the theme's layout slides from it.
public struct ProThemeFile: Sendable {
    public let theme: Theme
    let document: RVData_Template.Document

    public init(data: Data) throws(ProThemeFileError) {
        let document: RVData_Template.Document
        do {
            document = try RVData_Template.Document(serializedBytes: data)
        } catch {
            throw .notATheme("it can't be read as a ProPresenter theme")
        }
        guard !document.slides.isEmpty else {
            throw .notATheme("it has no theme slides")
        }
        // Another ProPresenter file (a presentation) can decode without an error, but its
        // slides, if any, are bytes of other fields: they have no base slide with an id.
        // Unknown fields alone don't decide: a newer ProPresenter may add some to a theme.
        guard document.slides.allSatisfy({ !$0.baseSlide.uuid.string.isEmpty }) else {
            throw .notATheme("it isn't a ProPresenter theme: a slide has no id")
        }
        self.document = document
        self.theme = Theme(layouts: document.slides.map(Layout.init(themeSlide:)))
    }

    /// Reads the file (an error here is the file system's) and decodes it.
    public init(contentsOf url: URL) throws {
        try self.init(data: Data(contentsOf: url))
    }

    /// Copies `file` into `folder`, which is emptied first (made when missing), and reads the copy
    /// (PL-2): the file itself, usually inside ProPresenter's folders, is only ever read, by the copy.
    public static func readCopy(of file: URL, into folder: URL) throws(ProThemeFileError) -> ProThemeFile {
        let files = FileManager.default
        let copy = folder.appendingPathComponent(file.lastPathComponent)
        do {
            if files.fileExists(atPath: folder.path) { try files.removeItem(at: folder) }
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            try files.copyItem(at: file, to: copy)
        } catch {
            if isRefusal(error) { throw .notAllowed }
            throw isMissing(error) ? .notFound : .unreadable
        }
        guard let data = try? Data(contentsOf: copy) else { throw .unreadable }
        return try ProThemeFile(data: data)
    }

    /// The file system refused the read: macOS's privacy rules (a folder such as Documents the
    /// app wasn't allowed into) or the file's permissions.
    private static func isRefusal(_ error: any Error) -> Bool {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain, error.code == CocoaError.fileReadNoPermission.rawValue { return true }
        let posix = error.domain == NSPOSIXErrorDomain ? error : error.userInfo[NSUnderlyingErrorKey] as? NSError
        return posix?.domain == NSPOSIXErrorDomain && [Int(EPERM), Int(EACCES)].contains(posix?.code ?? 0)
    }

    /// Nothing is at the file's path.
    private static func isMissing(_ error: any Error) -> Bool {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain,
           [CocoaError.fileNoSuchFile.rawValue, CocoaError.fileReadNoSuchFile.rawValue].contains(error.code) { return true }
        let posix = error.domain == NSPOSIXErrorDomain ? error : error.userInfo[NSUnderlyingErrorKey] as? NSError
        return posix?.domain == NSPOSIXErrorDomain && posix?.code == Int(ENOENT)
    }
}

public enum ProThemeFileError: ExplainedError, Equatable {
    /// The string says why, in words for the user: lowercase, without a full stop, as it ends
    /// the sentence.
    case notATheme(String)
    /// Nothing is at the file's path (`readCopy`).
    case notFound
    /// The file is there but can't be read (`readCopy`).
    case unreadable
    /// The file system refused to read the file or its folder (`readCopy`).
    case notAllowed

    public func sentence(themeFile: String) -> String {
        let theme = Explanation.themeFile(themeFile)
        return switch self {
        case .notATheme(let why): "\(theme) can't be used: \(why)"
        case .notFound: "can't find \(theme)"
        case .unreadable: "can't read \(theme)"
        case .notAllowed: "not allowed to read \(theme)"
        }
    }
}

// MARK: - Mapping the decoded file to the theme model

private extension Layout {
    init(themeSlide slide: RVData_Template.Slide) {
        let base = slide.baseSlide
        self.init(
            id: base.uuid.string,
            name: slide.name,
            size: CGSize(width: base.size.width, height: base.size.height),
            // Shapes and images without text are not boxes.
            boxes: base.elements.map(\.element).filter(\.hasText).map(Box.init(element:))
        )
    }
}

private extension Box {
    init(element: RVData_Graphics.Element) {
        let bounds = element.bounds
        self.init(
            id: element.uuid.string,
            name: element.name,
            frame: CGRect(
                x: bounds.origin.x, y: bounds.origin.y,
                width: bounds.size.width, height: bounds.size.height
            ),
            style: BoxStyle(text: element.text)
        )
    }
}

private extension BoxStyle {
    init(text: RVData_Graphics.Text) {
        let attributes = text.attributes
        let paragraph = attributes.paragraphStyle
        self.init(
            fontName: attributes.font.name,
            fontSize: attributes.font.size,
            textColor: RGBAColor(fill: attributes.fill),
            alignment: Alignment(paragraph.alignment),
            verticalAlignment: VerticalAlignment(text.verticalAlignment),
            margins: Margins(
                top: text.margins.top, left: text.margins.left,
                bottom: text.margins.bottom, right: text.margins.right
            ),
            lineHeightMultiple: paragraph.lineHeightMultiple,
            lineSpacing: paragraph.lineSpacing,
            paragraphSpacingBefore: paragraph.paragraphSpacingBefore,
            paragraphSpacingAfter: paragraph.paragraphSpacing,
            kerning: attributes.kerning,
            defaultTabInterval: paragraph.defaultTabInterval,
            capitalization: Capitalization(attributes.capitalization),
            shrinksTextToFit: Self.shrinks(text.scaleBehavior)
        )
    }
}

private extension BoxStyle {
    /// Only behaviors that scale the font down keep text inside the box. Adjusting the
    /// container grows the box instead, and scaling up only never shrinks.
    static func shrinks(_ behavior: RVData_Graphics.Text.ScaleBehavior) -> Bool {
        switch behavior {
        case .scaleFontDown, .scaleFontUpDown: true
        case .none, .adjustContainerHeight, .scaleFontUp, .UNRECOGNIZED: false
        }
    }
}

private extension RGBAColor {
    /// A solid fill gives its color. A gradient, cut-out or media fill has no one color;
    /// white, ProPresenter's default text color, stands in for it.
    init(fill: RVData_Graphics.Text.Attributes.OneOf_Fill?) {
        guard case .textSolidFill(let color) = fill else {
            self.init(red: 1, green: 1, blue: 1, alpha: 1)
            return
        }
        self.init(
            red: Double(color.red), green: Double(color.green),
            blue: Double(color.blue), alpha: Double(color.alpha)
        )
    }
}

private extension BoxStyle.Alignment {
    init(_ alignment: RVData_Graphics.Text.Attributes.Alignment) {
        switch alignment {
        case .right: self = .right
        case .center: self = .center
        case .justified: self = .justified
        // Natural writes the same RTF as left and reads back as left.
        case .left, .natural, .UNRECOGNIZED: self = .left
        }
    }
}

private extension BoxStyle.VerticalAlignment {
    init(_ alignment: RVData_Graphics.Text.VerticalAlignment) {
        switch alignment {
        case .middle: self = .middle
        case .bottom: self = .bottom
        case .top, .UNRECOGNIZED: self = .top
        }
    }
}

private extension BoxStyle.Capitalization {
    init(_ capitalization: RVData_Graphics.Text.Attributes.Capitalization) {
        switch capitalization {
        case .allCaps: self = .allCaps
        case .smallCaps: self = .smallCaps
        case .titleCase: self = .titleCase
        case .startCase: self = .startCase
        case .none, .UNRECOGNIZED: self = .none
        }
    }
}
