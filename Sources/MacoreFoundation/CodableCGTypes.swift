import CoreGraphics

// MARK: - Codable CGRect

/// JSON-serializable rectangle: [x, y, width, height]
public struct CodableRect: Codable, Sendable, Equatable {
    public var x, y, width, height: CGFloat

    public init(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public init(_ rect: CGRect) {
        self.x = rect.origin.x
        self.y = rect.origin.y
        self.width = rect.size.width
        self.height = rect.size.height
    }

    public var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

// MARK: - Codable CGPoint

/// JSON-serializable point: [x, y]
public struct CodablePoint: Codable, Sendable, Equatable {
    public var x, y: CGFloat

    public init(x: CGFloat, y: CGFloat) {
        self.x = x
        self.y = y
    }

    public init(_ point: CGPoint) {
        self.x = point.x
        self.y = point.y
    }

    public var cgPoint: CGPoint {
        CGPoint(x: x, y: y)
    }
}
