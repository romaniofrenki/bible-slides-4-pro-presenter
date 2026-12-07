import AppKit
import ProPresenterSchema
import SlidesCore

/// Makes slides from one layout of a theme file: a deep copy of the layout's base slide with a
/// fresh UUID for the slide and every element, and for each box the deck mentions its text as
/// RTF, no `custom_attributes`, and its frame when the deck sets one. Every other field is the
/// theme's.
struct SlideCopier {
    private let template: RVData_Slide
    private let layout: Layout

    init(layoutID: Layout.ID, themeFile: ProThemeFile) throws(ProPresentationFileError) {
        guard
            let layout = themeFile.theme.layout(id: layoutID),
            let slide = themeFile.document.slides.first(where: { $0.baseSlide.uuid.string == layoutID })
        else { throw .unknownLayout(layoutID) }
        self.layout = layout
        self.template = slide.baseSlide
    }

    func copy(with boxes: [Box.ID: DeckBox], makeUUID: () -> UUID) throws(ProPresentationFileError) -> RVData_Slide {
        // Sorted, so the same deck always reports the same box.
        for id in boxes.keys.sorted() where layout.box(id: id) == nil {
            throw .unknownBox(id, layout: layout.id)
        }
        var slide = template
        slide.uuid = RVData_UUID(makeUUID())
        for index in slide.elements.indices {
            let themeID = slide.elements[index].element.uuid.string
            slide.elements[index].element.uuid = RVData_UUID(makeUUID())
            guard let content = boxes[themeID], let box = layout.box(id: themeID) else { continue }
            slide.elements[index].element.text.rtfData = try Self.rtf(content.text, style: box.style)
            slide.elements[index].element.text.attributes.customAttributes = []
            if let frame = content.frame {
                slide.elements[index].element.bounds = RVData_Graphics.Rect(frame)
            }
        }
        return slide
    }

    /// The RTF of the styler's written string, with no document attributes: Cocoa then writes
    /// ProPresenter's own bytes, and an empty text gives ProPresenter's empty slot
    /// (docs/research/2026-12-07-rtf-through-nsattributedstring.md).
    private static func rtf(_ text: BoxText, style: BoxStyle) throws(ProPresentationFileError) -> Data {
        let string: NSAttributedString
        do {
            string = try Styler.writtenString(for: text, style: style)
        } catch {
            switch error {
            case .fontNotFound(let name): throw .fontNotFound(name)
            }
        }
        // Writing RTF from an attributed string has no failure Cocoa reports for these attributes.
        return try! string.data(
            from: NSRange(location: 0, length: string.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
    }
}

private extension RVData_Graphics.Rect {
    init(_ frame: CGRect) {
        self.init()
        origin.x = frame.origin.x
        origin.y = frame.origin.y
        size.width = frame.size.width
        size.height = frame.size.height
    }
}
