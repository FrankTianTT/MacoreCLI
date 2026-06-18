import Foundation
import Testing
@testable import MacoreCore
import MacoreFoundation

// MARK: - DefaultSpatialClusterer Tests

@Suite
struct DefaultSpatialClustererTests {
    @Test func emptyBlocksReturnsEmptyLines() {
        let clusterer = DefaultSpatialClusterer()
        let lines = clusterer.mergeIntoLines([], tolerance: 5)
        #expect(lines.isEmpty)
    }

    @Test func emptyLinesReturnsEmptyRegions() {
        let clusterer = DefaultSpatialClusterer()
        let regions = clusterer.splitRegions([], gapThreshold: 2.0)
        #expect(regions.isEmpty)
    }

    @Test func singleBlockReturnsOneLine() {
        let obs = TextObservation(text: "Hello", boundingBox: CGRect(x: 0, y: 0, width: 50, height: 20), confidence: 0.95)
        let clusterer = DefaultSpatialClusterer()
        let lines = clusterer.mergeIntoLines([obs], tolerance: 5)
        #expect(lines.count == 1)
        #expect(lines[0].text == "Hello")
    }

    @Test func blocksOnSameYAreGroupedIntoOneLine() {
        let blocks = [
            TextObservation(text: "File", boundingBox: CGRect(x: 10, y: 20, width: 30, height: 16), confidence: 0.99),
            TextObservation(text: "Edit", boundingBox: CGRect(x: 50, y: 20, width: 30, height: 16), confidence: 0.98),
            TextObservation(text: "View", boundingBox: CGRect(x: 90, y: 20, width: 30, height: 16), confidence: 0.97),
        ]
        let clusterer = DefaultSpatialClusterer()
        let lines = clusterer.mergeIntoLines(blocks, tolerance: 5)
        #expect(lines.count == 1)
        #expect(lines[0].text.contains("File"))
        #expect(lines[0].text.contains("Edit"))
        #expect(lines[0].text.contains("View"))
    }

    @Test func blocksOnDifferentYCreateSeparateLines() {
        let blocks = [
            TextObservation(text: "Top", boundingBox: CGRect(x: 10, y: 10, width: 30, height: 16), confidence: 0.9),
            TextObservation(text: "Bottom", boundingBox: CGRect(x: 10, y: 60, width: 50, height: 16), confidence: 0.9),
        ]
        let clusterer = DefaultSpatialClusterer()
        let lines = clusterer.mergeIntoLines(blocks, tolerance: 5)
        #expect(lines.count == 2)
        #expect(lines[0].text == "Top")
        #expect(lines[1].text == "Bottom")
    }

    @Test func linesWithLargeVerticalGapCreateSeparateRegions() {
        // Use normalized coordinates (0.0–1.0, matching Vision framework output).
        let line1 = TextLine(text: "Header", bounds: CGRect(x: 0, y: 0.02, width: 0.5, height: 0.05), confidence: 0.95)
        let line2 = TextLine(text: "Content", bounds: CGRect(x: 0, y: 0.5, width: 0.5, height: 0.05), confidence: 0.95)
        let clusterer = DefaultSpatialClusterer()
        let regions = clusterer.splitRegions([line1, line2], gapThreshold: 1.5)
        #expect(regions.count == 2)
        #expect(regions[0].verticalPosition == .top)
        #expect(regions[1].verticalPosition == .middle)
    }

    @Test func adjacentLinesStayInOneRegion() {
        let line1 = TextLine(text: "Line 1", bounds: CGRect(x: 0, y: 0, width: 100, height: 16), confidence: 0.9)
        let line2 = TextLine(text: "Line 2", bounds: CGRect(x: 0, y: 18, width: 100, height: 16), confidence: 0.9)
        let line3 = TextLine(text: "Line 3", bounds: CGRect(x: 0, y: 36, width: 100, height: 16), confidence: 0.9)
        let clusterer = DefaultSpatialClusterer()
        let regions = clusterer.splitRegions([line1, line2, line3], gapThreshold: 2.0)
        #expect(regions.count == 1)
    }
}

// MARK: - HeuristicPatternMatcher Tests

@Suite
struct HeuristicPatternMatcherTests {
    @Test func emptyRegionsReturnsEmptyTree() {
        let matcher = HeuristicPatternMatcher()
        let tree = matcher.recognizePatterns([], imageSize: CGSize(width: 1440, height: 900))
        #expect(tree.children.isEmpty)
        #expect(tree.orientation == "landscape")
    }

    @Test func topRegionClassifiedAsNavigationBar() {
        let line = TextLine(text: "← Back", bounds: CGRect(x: 0, y: 2, width: 60, height: 40), confidence: 0.9)
        let region = UIRegion(bounds: CGRect(x: 0, y: 0, width: 1440, height: 44), lines: [line], verticalPosition: .top)
        let matcher = HeuristicPatternMatcher()
        let tree = matcher.recognizePatterns([region], imageSize: CGSize(width: 1440, height: 900))
        #expect(tree.children.count == 1)
        #expect(tree.children[0].type == "navigation_bar")
        #expect(tree.children[0].children.first?.type == "button")
        #expect(tree.children[0].children.first?.action == "click")
    }

    @Test func bottomRegionClassifiedAsTabBar() {
        let line = TextLine(text: "Home", bounds: CGRect(x: 0, y: 876, width: 60, height: 24), confidence: 0.9)
        let region = UIRegion(bounds: CGRect(x: 0, y: 876, width: 1440, height: 24), lines: [line], verticalPosition: .bottom)
        let matcher = HeuristicPatternMatcher()
        let tree = matcher.recognizePatterns([region], imageSize: CGSize(width: 1440, height: 900))
        #expect(tree.children[0].type == "tab_bar")
        #expect(tree.children[0].children.first?.type == "tab_item")
    }

    @Test func middleRegionWithManyEvenlySpacedLinesClassifiedAsList() {
        let lines: [TextLine] = (0..<5).map { i in
            TextLine(text: "Item \(i)", bounds: CGRect(x: 20, y: 100 + Double(i) * 24, width: 200, height: 20), confidence: 0.95)
        }
        let region = UIRegion(
            bounds: CGRect(x: 20, y: 100, width: 200, height: 120),
            lines: lines,
            verticalPosition: .middle
        )
        let matcher = HeuristicPatternMatcher()
        let tree = matcher.recognizePatterns([region], imageSize: CGSize(width: 1440, height: 900))
        #expect(tree.children[0].type == "list")
        #expect(tree.children[0].children.count == 5)
        #expect(tree.children[0].children[0].type == "list_item")
    }

    @Test func middleRegionWithFewLinesClassifiedAsTextBlock() {
        let lines = [
            TextLine(text: "Hello", bounds: CGRect(x: 20, y: 200, width: 100, height: 20), confidence: 0.9)
        ]
        let region = UIRegion(bounds: CGRect(x: 20, y: 200, width: 100, height: 20), lines: lines, verticalPosition: .middle)
        let matcher = HeuristicPatternMatcher()
        let tree = matcher.recognizePatterns([region], imageSize: CGSize(width: 1440, height: 900))
        #expect(tree.children[0].type == "text_block")
    }

    @Test func screenTreeOrientationDetectedCorrectly() {
        let matcher = HeuristicPatternMatcher()
        let portrait = matcher.recognizePatterns([], imageSize: CGSize(width: 900, height: 1440))
        #expect(portrait.orientation == "portrait")
        let landscape = matcher.recognizePatterns([], imageSize: CGSize(width: 1440, height: 900))
        #expect(landscape.orientation == "landscape")
    }
}

// MARK: - ScreenTreeBuilder Tests

@Suite
struct ScreenTreeBuilderTests {
    @Test func buildsCorrectTreeFromMockObservations() async throws {
        let observations = [
            // Top bar items (navigation)
            TextObservation(text: "File", boundingBox: CGRect(x: 0.02, y: 0.01, width: 0.04, height: 0.02), confidence: 0.99),
            TextObservation(text: "Edit", boundingBox: CGRect(x: 0.07, y: 0.01, width: 0.04, height: 0.02), confidence: 0.98),
            // Middle content
            TextObservation(text: "Item 1", boundingBox: CGRect(x: 0.05, y: 0.2, width: 0.1, height: 0.02), confidence: 0.97),
            TextObservation(text: "Item 2", boundingBox: CGRect(x: 0.05, y: 0.25, width: 0.1, height: 0.02), confidence: 0.96),
            TextObservation(text: "Item 3", boundingBox: CGRect(x: 0.05, y: 0.3, width: 0.1, height: 0.02), confidence: 0.95),
            // Bottom item
            TextObservation(text: "Home", boundingBox: CGRect(x: 0.01, y: 0.95, width: 0.05, height: 0.03), confidence: 0.94),
        ]

        let builder = ScreenTreeBuilder()
        let tree = try await builder.buildTree(from: observations, imageSize: CGSize(width: 1.0, height: 1.0))

        #expect(!tree.children.isEmpty)
    }

    @Test func emptyObservationsReturnsEmptyTree() async throws {
        let builder = ScreenTreeBuilder()
        let tree = try await builder.buildTree(from: [], imageSize: CGSize(width: 1440, height: 900))
        #expect(tree.children.isEmpty)
        #expect(tree.orientation == "landscape")
    }

    @Test func singleObservationReturnsTree() async throws {
        let obs = TextObservation(text: "Hello", boundingBox: CGRect(x: 0.1, y: 0.1, width: 0.1, height: 0.02), confidence: 0.99)
        let builder = ScreenTreeBuilder()
        let tree = try await builder.buildTree(from: [obs], imageSize: CGSize(width: 1440, height: 900))
        #expect(!tree.children.isEmpty)
    }
}
