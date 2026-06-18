import Foundation
import MacoreFoundation

/// Heuristic UI pattern matcher. Recognizes navigation bars, lists, buttons, tab bars
/// from spatial regions and their text contents.
public final class HeuristicPatternMatcher: UIPatternMatching, Sendable {
    public init() {}

    public func recognizePatterns(
        _ regions: [UIRegion],
        imageSize: CGSize
    ) -> ScreenTree {
        var children: [UINode] = []

        for region in regions {
            let node = classifyRegion(region, imageSize: imageSize)
            children.append(node)
        }

        return ScreenTree(
            appName: nil,
            bounds: CGRect(origin: .zero, size: imageSize),
            orientation: imageSize.width > imageSize.height ? "landscape" : "portrait",
            children: children
        )
    }

    // MARK: - Classification

    private func classifyRegion(_ region: UIRegion, imageSize: CGSize) -> UINode {
        switch region.verticalPosition {
        case .top:
            return makeNavigationBar(region)
        case .bottom:
            return makeTabBar(region)
        case .middle:
            return classifyMiddleRegion(region)
        }
    }

    private func makeNavigationBar(_ region: UIRegion) -> UINode {
        let children: [UINode] = region.lines.map { line in
            UINode(
                type: "button",
                label: line.text,
                bounds: line.bounds.cgRect,
                action: "click",
                center: CGPoint(
                    x: line.bounds.cgRect.midX,
                    y: line.bounds.cgRect.midY
                )
            )
        }

        return UINode(
            type: "navigation_bar",
            label: nil,
            bounds: region.bounds.cgRect,
            children: children
        )
    }

    private func makeTabBar(_ region: UIRegion) -> UINode {
        let children: [UINode] = region.lines.map { line in
            UINode(
                type: "tab_item",
                label: line.text,
                bounds: line.bounds.cgRect,
                action: "click",
                center: CGPoint(x: line.bounds.cgRect.midX, y: line.bounds.cgRect.midY)
            )
        }

        return UINode(
            type: "tab_bar",
            label: nil,
            bounds: region.bounds.cgRect,
            children: children
        )
    }

    private func classifyMiddleRegion(_ region: UIRegion) -> UINode {
        // Heuristic: if region has many lines with similar y-spacing → list
        if isList(region.lines) {
            let items: [UINode] = region.lines.map { line in
                UINode(
                    type: "list_item",
                    label: line.text,
                    bounds: line.bounds.cgRect,
                    action: "click",
                    center: CGPoint(x: line.bounds.cgRect.midX, y: line.bounds.cgRect.midY)
                )
            }
            return UINode(type: "list", label: nil, bounds: region.bounds.cgRect, children: items)
        }

        // Otherwise: generic text region
        let combinedText = region.lines.map(\.text).joined(separator: "\n")
        return UINode(
            type: "text_block",
            label: combinedText,
            bounds: region.bounds.cgRect
        )
    }

    private func isList(_ lines: [TextLine]) -> Bool {
        guard lines.count >= 3 else { return false }

        // Calculate spacing between consecutive lines
        let spacings: [CGFloat] = zip(lines, lines.dropFirst()).map { prev, curr in
            let prevBottom = prev.bounds.y + prev.bounds.height
            return curr.bounds.y - prevBottom
        }

        // If all spacings are similar (within 30% of mean), it's a list
        guard !spacings.isEmpty else { return false }
        let meanSpacing = spacings.reduce(0, +) / CGFloat(spacings.count)
        let variance = spacings.map { abs($0 - meanSpacing) }.reduce(0, +) / CGFloat(spacings.count)

        return variance < meanSpacing * 0.3
    }
}
