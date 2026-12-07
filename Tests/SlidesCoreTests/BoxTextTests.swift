import SlidesCore
import Testing

@Suite("BoxText")
struct BoxTextTests {
    typealias Segment = BoxText.Segment

    @Test(arguments: [
        (BoxText.empty, true),
        (BoxText([]), true),
        (BoxText(plain: ""), true),
        (BoxText([Segment(text: ""), Segment(text: "")]), true),
        (BoxText([Segment(text: "", verseNumber: 3)]), false),
        (BoxText(plain: " "), false),
        (BoxText(plain: "Hello there."), false),
    ])
    func emptiness(text: BoxText, isEmpty: Bool) {
        #expect(text.isEmpty == isEmpty)
    }

    @Test func plainInit() {
        let text = BoxText(plain: "Пример 1:2")

        #expect(text == BoxText([Segment(text: "Пример 1:2")]))
        #expect(text.segments.count == 1)
        #expect(text.segments[0].verseNumber == nil)
        #expect(text.segments[0].unitID == nil)
    }

    @Test func partDefaultsToNil() {
        let whole = Segment(text: "Lorem", verseNumber: 1)
        #expect(whole.part == nil)

        let second = Segment(text: "ipsum", unitID: nil, part: .init(index: 2, count: 3))
        #expect(second.part == BoxText.Segment.Part(index: 2, count: 3))
        #expect(second != Segment(text: "ipsum"))
    }
}
