import Foundation
import MacoreFoundation

/// Default spatial clustering implementation using heuristic rules.
/// Merges text blocks into lines, then splits lines into UI regions.
public final class DefaultSpatialClusterer: SpatialClustering, Sendable {
    public init() {}

    public func mergeIntoLines(
        _ blocks: [TextObservation],
        tolerance: CGFloat = 5
    ) -> [TextLine] {
        guard !blocks.isEmpty else { return [] }

        // Sort by y (vertical), then x (horizontal)
        let sorted = blocks.sorted { a, b in
            if abs(a.boundingBox.y - b.boundingBox.y) <= tolerance {
                return a.boundingBox.x < b.boundingBox.x
            }
            return a.boundingBox.y < b.boundingBox.y
        }

        var lines: [TextLine] = []
        var currentLineBlocks: [TextObservation] = []
        var currentLineBottom: CGFloat = sorted[0].boundingBox.y

        for block in sorted {
            let blockTop = block.boundingBox.y
            let blockBottom = block.boundingBox.y + block.boundingBox.height

            // If this block is on the same line (within tolerance)
            if abs(blockTop - currentLineBottom) <= tolerance * 2
                || abs(blockBottom - currentLineBottom) <= tolerance * 2
            {
                currentLineBlocks.append(block)
                currentLineBottom = (currentLineBottom + blockBottom) / 2
            } else {
                // Finish current line, start new one
                if !currentLineBlocks.isEmpty {
                    lines.append(makeLine(from: currentLineBlocks))
                }
                currentLineBlocks = [block]
                currentLineBottom = blockBottom
            }
        }

        if !currentLineBlocks.isEmpty {
            lines.append(makeLine(from: currentLineBlocks))
        }

        return lines
    }

    public func splitRegions(
        _ lines: [TextLine],
        gapThreshold: Double = 2.0
    ) -> [UIRegion] {
        guard !lines.isEmpty else { return [] }

        // Calculate median line height
        let heights = lines.map { $0.bounds.height }
        let medianHeight = heights.sorted()[heights.count / 2]
        let gapSize = medianHeight * gapThreshold

        var regions: [UIRegion] = []
        var currentRegionLines: [TextLine] = []
        var regionTop: CGFloat = lines[0].bounds.y

        for (i, line) in lines.enumerated() {
            if i == 0 {
                currentRegionLines.append(line)
                regionTop = line.bounds.y
                continue
            }

            let prevBottom = currentRegionLines.last!.bounds.y + currentRegionLines.last!.bounds.height
            let currentTop = line.bounds.y
            let gap = currentTop - prevBottom

            if gap > gapSize {
                // Large gap → new region
                if !currentRegionLines.isEmpty {
                    regions.append(makeRegion(lines: currentRegionLines, top: regionTop))
                }
                currentRegionLines = [line]
                regionTop = line.bounds.y
            } else {
                currentRegionLines.append(line)
            }
        }

        if !currentRegionLines.isEmpty {
            regions.append(makeRegion(lines: currentRegionLines, top: regionTop))
        }

        return regions
    }

    // MARK: - Private

    private func makeLine(from blocks: [TextObservation]) -> TextLine {
        let sorted = blocks.sorted { $0.boundingBox.x < $1.boundingBox.x }
        let text = sorted.map(\.text).joined(separator: " ")
        let avgConfidence = sorted.map(\.confidence).reduce(0, +) / Float(sorted.count)

        let minX = sorted.map { $0.boundingBox.x }.min() ?? 0
        let minY = sorted.map { $0.boundingBox.y }.min() ?? 0
        let maxX = sorted.map { $0.boundingBox.x + $0.boundingBox.width }.max() ?? 0
        let maxY = sorted.map { $0.boundingBox.y + $0.boundingBox.height }.max() ?? 0

        return TextLine(
            text: text,
            bounds: CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY),
            confidence: avgConfidence
        )
    }

    private func makeRegion(lines: [TextLine], top: CGFloat) -> UIRegion {
        let bottomLine = lines.last!
        let bottom = bottomLine.bounds.y + bottomLine.bounds.height
        let left = lines.map { $0.bounds.x }.min() ?? 0
        let right = lines.map { $0.bounds.x + $0.bounds.width }.max() ?? 0

        // Determine vertical position relative to screen
        let vPos: UIRegion.VerticalPosition
        if top < 0.1 { vPos = .top }
        else if bottom > 0.9 { vPos = .bottom }
        else { vPos = .middle }

        return UIRegion(
            bounds: CGRect(x: left, y: top, width: right - left, height: bottom - top),
            lines: lines,
            verticalPosition: vPos
        )
    }
}
