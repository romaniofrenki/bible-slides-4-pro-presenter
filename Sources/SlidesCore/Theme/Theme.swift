import CoreGraphics

/// The layouts of one theme file: what the app can put text into.
public struct Theme: Equatable, Sendable {
    public var layouts: [Layout]

    public init(layouts: [Layout]) {
        self.layouts = layouts
    }

    public func layout(id: Layout.ID) -> Layout? {
        layouts.first { $0.id == id }
    }
}

/// One theme slide: a canvas with text boxes.
public struct Layout: Equatable, Sendable, Identifiable {
    /// The theme slide's UUID.
    public var id: String
    public var name: String
    /// The canvas size, in points.
    public var size: CGSize
    public var boxes: [Box]

    public init(id: String, name: String, size: CGSize, boxes: [Box]) {
        self.id = id
        self.name = name
        self.size = size
        self.boxes = boxes
    }

    public func box(id: Box.ID) -> Box? {
        boxes.first { $0.id == id }
    }
}

/// One text box of a layout.
public struct Box: Equatable, Sendable, Identifiable {
    /// The element's UUID.
    public var id: String
    /// May be empty: older themes have unnamed boxes.
    public var name: String
    /// Origin and size on the canvas, in points.
    public var frame: CGRect
    public var style: BoxStyle

    public init(id: String, name: String, frame: CGRect, style: BoxStyle) {
        self.id = id
        self.name = name
        self.frame = frame
        self.style = style
    }
}

public struct RGBAColor: Equatable, Sendable, Codable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}
