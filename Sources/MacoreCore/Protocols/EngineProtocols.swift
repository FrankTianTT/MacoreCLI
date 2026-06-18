import Foundation
import MacoreFoundation

public protocol SpatialClustering: Sendable {
    func mergeIntoLines(
        _ blocks: [TextObservation],
        tolerance: CGFloat
    ) -> [TextLine]

    func splitRegions(
        _ lines: [TextLine],
        gapThreshold: Double
    ) -> [UIRegion]
}

public protocol UIPatternMatching: Sendable {
    func recognizePatterns(
        _ regions: [UIRegion],
        imageSize: CGSize
    ) -> ScreenTree
}

public protocol ScreenTreeBuilding: Sendable {
    func buildTree(
        from observations: [TextObservation],
        imageSize: CGSize
    ) async throws -> ScreenTree
}

public protocol Retriever: Sendable {
    func index(_ documents: [Document]) async throws
    func search(
        query: String,
        topK: Int
    ) async throws -> [RetrievalResult]
}

public protocol CommandHandler: Sendable {
    associatedtype Request: Codable & Sendable
    associatedtype Response: Codable & Sendable

    func handle(_ request: Request) async throws -> CommandResult<Response>
}
