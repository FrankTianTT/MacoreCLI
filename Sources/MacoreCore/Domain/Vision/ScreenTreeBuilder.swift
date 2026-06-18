import Foundation
import MacoreFoundation

/// Builds a semantic UI tree from OCR text observations.
/// Orchestrates SpatialClustering and UIPatternMatching strategies.
public final class ScreenTreeBuilder: ScreenTreeBuilding, Sendable {
    private let clusterer: any SpatialClustering
    private let patternMatcher: any UIPatternMatching

    public init(
        clusterer: any SpatialClustering = DefaultSpatialClusterer(),
        patternMatcher: any UIPatternMatching = HeuristicPatternMatcher()
    ) {
        self.clusterer = clusterer
        self.patternMatcher = patternMatcher
    }

    public func buildTree(
        from observations: [TextObservation],
        imageSize: CGSize
    ) async throws -> ScreenTree {
        let lines = clusterer.mergeIntoLines(observations, tolerance: 5)
        let regions = clusterer.splitRegions(lines, gapThreshold: 2.0)
        return patternMatcher.recognizePatterns(regions, imageSize: imageSize)
    }
}
