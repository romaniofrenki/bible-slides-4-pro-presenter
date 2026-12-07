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
        var newIDs: [String: String] = [:]
        for index in slide.elements.indices {
            let themeID = slide.elements[index].element.uuid.string
            slide.elements[index].element.uuid = RVData_UUID(makeUUID())
            if !themeID.isEmpty { newIDs[themeID] = slide.elements[index].element.uuid.string }
            guard let content = boxes[themeID], let box = layout.box(id: themeID) else { continue }
            slide.elements[index].element.text.rtfData = try Self.rtf(content.text, style: box.style)
            slide.elements[index].element.text.attributes.customAttributes = []
            if let frame = content.frame {
                slide.elements[index].element.bounds = RVData_Graphics.Rect(frame)
            }
        }
        Self.relink(&slide, newIDs: newIDs)
        return slide
    }

    /// The slide with everything a copy may change blanked out: the slide's UUID, every
    /// element's UUID and the references between elements, the text's RTF and custom
    /// attributes, and the bounds. A copy and the layout it came from normalize to the same slide.
    static func normalized(_ slide: RVData_Slide) -> RVData_Slide {
        var slide = slide
        slide.clearUuid()
        for index in slide.elements.indices {
            slide.elements[index].element.clearUuid()
            slide.elements[index].element.clearBounds()
            if slide.elements[index].element.hasText {
                slide.elements[index].element.text.rtfData = Data()
                slide.elements[index].element.text.attributes.customAttributes = []
            }
        }
        mapReferences(in: &slide) { _ in "" }
        return slide
    }

    /// Points every reference between the slide's elements at the new UUIDs. A UUID that
    /// isn't an element of this slide stays as it is.
    private static func relink(_ slide: inout RVData_Slide, newIDs: [String: String]) {
        mapReferences(in: &slide) { newIDs[$0] }
    }

    /// Replaces every UUID by which the slide's elements refer to each other: the build order,
    /// each element's builds, and its data links to another element (alternate text and fill,
    /// visibility conditions). `replacement` gets each non-empty UUID and returns its new
    /// value, or nil to keep it. Fields are written only where a reference was replaced, so
    /// nothing absent gets created.
    private static func mapReferences(in slide: inout RVData_Slide, _ replacement: (String) -> String?) {
        func replaced(_ id: String) -> String? {
            id.isEmpty ? nil : replacement(id)
        }
        func replaced(_ ids: [RVData_UUID]) -> [RVData_UUID] {
            ids.map { id in replaced(id.string).map(RVData_UUID.init(string:)) ?? id }
        }
        slide.elementBuildOrder = replaced(slide.elementBuildOrder)
        slide.elementBuildOrderV2 = replaced(slide.elementBuildOrderV2)
        for index in slide.elements.indices {
            var element = slide.elements[index]
            if let id = replaced(element.buildIn.elementUuid.string) { element.buildIn.elementUuid.string = id }
            if let id = replaced(element.buildOut.elementUuid.string) { element.buildOut.elementUuid.string = id }
            for link in element.dataLinks.indices {
                if let id = replaced(element.dataLinks[link].alternateText.otherElementUuid.string) {
                    element.dataLinks[link].alternateText.otherElementUuid.string = id
                }
                if let id = replaced(element.dataLinks[link].alternateFill.otherElementUuid.string) {
                    element.dataLinks[link].alternateFill.otherElementUuid.string = id
                }
                for condition in element.dataLinks[link].visibilityLink.conditions.indices {
                    let other = element.dataLinks[link].visibilityLink.conditions[condition].elementVisibility.otherElementUuid
                    if let id = replaced(other.string) {
                        element.dataLinks[link].visibilityLink.conditions[condition].elementVisibility.otherElementUuid.string = id
                    }
                }
            }
            slide.elements[index] = element
        }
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
