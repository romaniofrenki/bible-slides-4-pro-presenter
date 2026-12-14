import AppKit
@testable import BibleSlidesUI
import Testing

/// E12-T03: the screenshot walk's windows are kept out of sight, so it can run on a Mac in use.
@MainActor
struct OutOfSightTests {
    private static func window(_ size: CGSize = CGSize(width: 300, height: 200)) -> NSWindow {
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
    }

    @Test func aHiddenWindowIsFullyTransparentAndLetsClicksThrough() {
        let window = Self.window()
        OutOfSight.hide(window)
        #expect(window.alphaValue == 0)
        #expect(window.ignoresMouseEvents)
    }

    /// A sheet, or a question asked on one, is a window of its own, made when it is begun: it is
    /// hidden as it is begun, before it shows (whether it ever showed is the screenshot test's to
    /// check, through the window server).
    @Test func aSheetBegunOnAnyWindowIsHidden() {
        let parent = Self.window(CGSize(width: 400, height: 300))
        OutOfSight.hide(parent)
        parent.orderFront(nil)
        defer { parent.orderOut(nil) }
        let sheet = Self.window()
        let hiding = OutOfSight.hideEverySheet()
        defer { NotificationCenter.default.removeObserver(hiding) }

        parent.beginSheet(sheet)
        defer { parent.endSheet(sheet) }
        #expect(parent.attachedSheet === sheet)
        #expect(sheet.alphaValue == 0)
        #expect(sheet.ignoresMouseEvents)
    }
}
