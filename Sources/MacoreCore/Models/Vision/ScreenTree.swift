import Foundation
import MacoreFoundation

/// A single recognized text block from Vision OCR.
public struct TextObservation: Codable, Sendable, Equatable {
    public let text: String
    public let boundingBox: CodableRect
    public let confidence: Float

    public init(text: String, boundingBox: CGRect, confidence: Float) {
        self.text = text
        self.boundingBox = CodableRect(boundingBox)
        self.confidence = confidence
    }

}

public struct ScreenTree: Codable, Sendable {
    public let appName: String?
    public let bounds: CodableRect
    public let orientation: String
    public let children: [UINode]

    public init(appName: String? = nil, bounds: CGRect, orientation: String = "landscape", children: [UINode] = []) {
        self.appName = appName
        self.bounds = CodableRect(bounds)
        self.orientation = orientation
        self.children = children
    }
}

public struct UINode: Codable, Sendable {
    public let type: String
    public let label: String?
    public let bounds: CodableRect
    public let children: [UINode]
    public let action: String?
    public let center: CodablePoint?

    public init(
        type: String,
        label: String? = nil,
        bounds: CGRect,
        children: [UINode] = [],
        action: String? = nil,
        center: CGPoint? = nil
    ) {
        self.type = type
        self.label = label
        self.bounds = CodableRect(bounds)
        self.children = children
        self.action = action
        self.center = center.map(CodablePoint.init)
    }
}

public struct TextLine: Codable, Sendable {
    public let text: String
    public let bounds: CodableRect
    public let confidence: Float

    public init(text: String, bounds: CGRect, confidence: Float) {
        self.text = text
        self.bounds = CodableRect(bounds)
        self.confidence = confidence
    }
}

public struct UIRegion: Codable, Sendable {
    public let bounds: CodableRect
    public let lines: [TextLine]
    public let verticalPosition: VerticalPosition

    public enum VerticalPosition: String, Codable, Sendable {
        case top, middle, bottom
    }

    public init(bounds: CGRect, lines: [TextLine], verticalPosition: VerticalPosition) {
        self.bounds = CodableRect(bounds)
        self.lines = lines
        self.verticalPosition = verticalPosition
    }
}
