import Foundation
@testable import SlidesCore
import Testing

/// The core's resource bundle, found without SwiftPM's crash when it is missing.
@Suite("Resource bundle")
struct ResourceBundleTests {
    @Test func findsTheBundleSwiftPMFinds() {
        #expect(ResourceBundle.bundle?.bundleURL == Bundle.module.bundleURL)
    }

    @Test func isNilWhereNoPlaceHoldsIt() throws {
        let empty = FileManager.default.temporaryDirectory.appendingPathComponent("ResourceBundleTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: empty) }

        #expect(ResourceBundle.find(in: [empty]) == nil)
        #expect(ResourceBundle.places.isEmpty == false)
    }

    /// `Bible Slides.app` keeps the bundle in `Contents/Resources` (Scripts/make-app.sh): the app
    /// finds it there, as the app's main bundle.
    @Test func findsTheBundleInAnAppsResources() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent("ResourceBundleTests-\(UUID().uuidString)")
        defer { try? files.removeItem(at: folder) }
        let app = folder.appendingPathComponent("Test.app")
        let resources = app.appendingPathComponent("Contents/Resources")
        try files.createDirectory(at: resources, withIntermediateDirectories: true)
        let plist: [String: Any] = ["CFBundleIdentifier": "app.bibleslides.ResourceBundleTests", "CFBundlePackageType": "APPL"]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: app.appendingPathComponent("Contents/Info.plist"))
        let copy = resources.appendingPathComponent(ResourceBundle.name)
        try files.copyItem(at: Bundle.module.bundleURL, to: copy)
        let main = try #require(Bundle(url: app))

        let found = ResourceBundle.find(in: ResourceBundle.places(main: main))

        #expect(found?.bundleURL.resolvingSymlinksInPath() == copy.resolvingSymlinksInPath())
    }
}
