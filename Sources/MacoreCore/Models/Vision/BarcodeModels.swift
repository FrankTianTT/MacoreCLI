import Foundation
import MacoreFoundation

/// Result of a barcode-detection operation.
public struct BarcodeDetectResult: Codable, Sendable, Equatable {
    public let payload: String
    public let type: String
    public let boundingBox: CodableRect

    public init(payload: String, type: String, boundingBox: CGRect) {
        self.payload = payload
        self.type = type
        self.boundingBox = CodableRect(boundingBox)
    }
}
