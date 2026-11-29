/// Trees: nested items with expand, collapse and a filter.
public enum SurfaceTree {}

public extension SurfaceTree {
    /// One node and its children. Identifiers are unique across the whole tree.
    struct Node<Item: Sendable & Hashable>:
        Sendable,
        Hashable,
        Identifiable
    {
        public var id: SurfaceIdentifier
        public var item: Item
        /// What the filter matches against.
        public var searchText: String
        public var children: [Node]

        public init(
            id: SurfaceIdentifier,
            item: Item,
            searchText: String,
            children: [Node] = []
        ) {
            self.id = id
            self.item = item
            self.searchText = searchText
            self.children = children
        }

        public var isBranch: Bool {
            !children.isEmpty
        }
    }

    /// One visible row, in display order.
    struct Row<Item: Sendable & Hashable>:
        Sendable,
        Hashable
    {
        public var node: Node<Item>
        public var depth: Int
        public var isExpanded: Bool
        public var isCurrent: Bool

        public var id: SurfaceIdentifier {
            node.id
        }

        public var isBranch: Bool {
            node.isBranch
        }
    }

    enum Error:
        Swift.Error,
        Sendable,
        Hashable
    {
        case duplicateIdentifier(SurfaceIdentifier)
    }

    /// Scores every candidate for a query at once, so a ranking library can
    /// score them against each other; a candidate left out does not match,
    /// higher ranks first. Siblings are ordered by their best score while
    /// filtering.
    typealias Matcher = @Sendable (
        _ query: String,
        _ candidates: [(id: SurfaceIdentifier, text: String)]
    ) -> [SurfaceIdentifier: Int]

    /// Case-insensitive, whitespace in the query ignored: a contiguous match
    /// scores by how early it starts, a scattered (subsequence) match scores 1.
    static let defaultMatcher: Matcher = { query, candidates in
        let needle = query.lowercased().filter { !$0.isWhitespace }
        guard !needle.isEmpty else {
            return [:]
        }
        var scores: [SurfaceIdentifier: Int] = [:]
        for candidate in candidates {
            let haystack = candidate.text.lowercased()
            if let range = haystack.range(of: needle) {
                scores[candidate.id] = 1000 - haystack.distance(from: haystack.startIndex, to: range.lowerBound)
                continue
            }
            var remaining = needle[...]
            for character in haystack where character == remaining.first {
                remaining.removeFirst()
                if remaining.isEmpty {
                    break
                }
            }
            if remaining.isEmpty {
                scores[candidate.id] = 1
            }
        }
        return scores
    }
}

private extension String {
    func range(
        of needle: String
    ) -> Range<String.Index>? {
        guard !needle.isEmpty, needle.count <= count else {
            return nil
        }
        var start = startIndex
        while let end = index(start, offsetBy: needle.count, limitedBy: endIndex) {
            if self[start..<end] == needle {
                return start..<end
            }
            guard start < endIndex else {
                break
            }
            start = index(after: start)
        }
        return nil
    }
}
