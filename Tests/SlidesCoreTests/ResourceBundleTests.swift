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
}
