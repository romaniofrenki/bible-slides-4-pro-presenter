import Foundation
import ProPresenterSchema
import SwiftProtobuf

/// A theme unlike `Basic theme`, built in code, for mappings other than the built-in ones (TH-3,
/// TH-4). Its layout and box names are its own, and no layout carries the `Basic theme` names:
///
/// - `Announcement`: one unnamed, middle-aligned box (`Text box 1`);
/// - `Scripture`: three boxes: a small `Heading` on top, the large `Passage` and `Source` below it;
/// - `Scripture Two`: four boxes for two languages, not listed in slot order.
///
/// The ids and the placeholder words are made up.
public enum SecondThemeFixture {
    public static let announcementLayoutID = "0E070007-0000-4000-8000-000000000001"
    public static let scriptureLayoutID = "0E070007-0000-4000-8000-000000000002"
    public static let scriptureTwoLayoutID = "0E070007-0000-4000-8000-000000000003"

    public static let announcementTextID = "0E070007-0000-4000-8000-000000000011"
    public static let headingID = "0E070007-0000-4000-8000-000000000021"
    public static let passageID = "0E070007-0000-4000-8000-000000000022"
    public static let sourceID = "0E070007-0000-4000-8000-000000000023"
    public static let upperTextID = "0E070007-0000-4000-8000-000000000031"
    public static let upperSourceID = "0E070007-0000-4000-8000-000000000032"
    public static let lowerTextID = "0E070007-0000-4000-8000-000000000033"
    public static let lowerSourceID = "0E070007-0000-4000-8000-000000000034"

    public static func document() -> RVData_Template.Document {
        typealias Fixture = BasicThemeFixture
        var document = RVData_Template.Document()
        document.applicationInfo.platform = .macos
        document.applicationInfo.application = .propresenter
        document.applicationInfo.applicationVersion.majorVersion = 21
        document.applicationInfo.applicationVersion.minorVersion = 2
        document.slides = [
            Fixture.layout(id: announcementLayoutID, name: "Announcement", boxes: [
                Fixture.textBox(
                    id: announcementTextID, name: "",
                    frame: (60, 60, 1800, 960), size: 70,
                    alignment: .center, vertical: .middle, placeholder: "Notice"
                ),
            ]),
            Fixture.layout(id: scriptureLayoutID, name: "Scripture", boxes: [
                Fixture.textBox(
                    id: headingID, name: "Heading",
                    frame: (60, 40, 1800, 120), size: 50,
                    alignment: .center, vertical: .top, placeholder: "Heading"
                ),
                Fixture.textBox(
                    id: passageID, name: "Passage",
                    frame: (60, 180, 1800, 640), size: 80,
                    alignment: .left, vertical: .top, placeholder: "Passage text"
                ),
                Fixture.textBox(
                    id: sourceID, name: "Source",
                    frame: (60, 860, 1800, 150), size: 54,
                    alignment: .right, vertical: .middle, placeholder: "Source"
                ),
            ]),
            Fixture.layout(id: scriptureTwoLayoutID, name: "Scripture Two", boxes: [
                Fixture.textBox(
                    id: lowerSourceID, name: "Lower source",
                    frame: (60, 990, 1800, 70), size: 44,
                    alignment: .right, vertical: .middle, placeholder: "Second source"
                ),
                Fixture.textBox(
                    id: upperTextID, name: "Upper text",
                    frame: (60, 30, 1800, 440), size: 64,
                    alignment: .left, vertical: .top, placeholder: "First text"
                ),
                Fixture.textBox(
                    id: upperSourceID, name: "Upper source",
                    frame: (60, 470, 1800, 70), size: 44,
                    alignment: .right, vertical: .middle, placeholder: "First source"
                ),
                Fixture.textBox(
                    id: lowerTextID, name: "Lower text",
                    frame: (60, 550, 1800, 440), size: 64,
                    alignment: .left, vertical: .top, placeholder: "Second text"
                ),
            ]),
        ]
        return document
    }

    public static func data() -> Data {
        // A document built in code always serializes.
        try! document().serializedData()
    }
}
