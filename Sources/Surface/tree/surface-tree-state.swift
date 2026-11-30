public extension SurfaceTree {
    /// Browsing a tree. Nodes start expanded; the state keeps the collapsed
    /// ones, the cursor and the filter. While filtering, a matching node shows
    /// its whole subtree and a non-matching node shows only to lead to matches,
    /// both expanded for display without touching what the user collapsed.
    struct State<Item: Sendable & Hashable>:
        Sendable
    {
        public private(set) var roots: [Node<Item>]
        public private(set) var collapsed: Swift.Set<SurfaceIdentifier>
        public private(set) var cursor: SurfaceIdentifier? {
            didSet {
                if cursor != oldValue {
                    markCurrent()
                }
            }
        }
        public private(set) var query: SurfaceTextInput.State
        /// Whether the filter is being typed.
        public private(set) var isEditingQuery: Bool
        public private(set) var rows: [Row<Item>]

        private let matcher: Matcher

        public init(
            roots: [Node<Item>],
            collapsed: Swift.Set<SurfaceIdentifier> = [],
            matcher: @escaping Matcher = SurfaceTree.defaultMatcher
        ) throws {
            try Self.validate(roots)
            self.roots = roots
            self.collapsed = collapsed
            self.cursor = nil
            self.query = SurfaceTextInput.State()
            self.isEditingQuery = false
            self.rows = []
            self.matcher = matcher
            rebuild(resettingCursor: false)
        }

        public var context: SurfaceContext {
            isEditingQuery ? .text : .items
        }

        public var isFiltering: Bool {
            !query.text.allSatisfy(\.isWhitespace)
        }

        public var currentIndex: Int? {
            cursor.flatMap { id in rows.firstIndex { $0.id == id } }
        }

        public var currentRow: Row<Item>? {
            currentIndex.map { rows[$0] }
        }

        /// Leaf rows shown while filtering: the matches a status line counts.
        public var matchCount: Int {
            rows.filter { !$0.isBranch }.count
        }

        /// Replaces the nodes. The cursor stays on its node while it is still
        /// shown, else moves to the first row; collapsed nodes that are gone
        /// are forgotten.
        public mutating func update(
            roots: [Node<Item>]
        ) throws {
            try Self.validate(roots)
            self.roots = roots
            let known = Swift.Set(Self.identifiers(in: roots))
            collapsed.formIntersection(known)
            rebuild(resettingCursor: false)
        }

        /// Makes a node current, expanding its ancestors so it is shown.
        /// `false` when the node is unknown or hidden by the filter.
        @discardableResult
        public mutating func select(
            _ identifier: SurfaceIdentifier
        ) -> Bool {
            guard let path = Self.path(to: identifier, in: roots) else {
                return false
            }
            collapsed.subtract(path.dropLast())
            rebuild(resettingCursor: false)
            guard rows.contains(where: { $0.id == identifier }) else {
                return false
            }
            let changed = cursor != identifier
            cursor = identifier
            return changed
        }

        /// The identifiers from the root down to the node's parent.
        public func ancestors(
            of identifier: SurfaceIdentifier
        ) -> [SurfaceIdentifier] {
            Array(Self.path(to: identifier, in: roots)?.dropLast() ?? [])
        }

        /// Sets the filter without typing it.
        public mutating func filter(
            _ text: String
        ) {
            query.replace(with: text)
            rebuild(resettingCursor: true)
        }

        public mutating func apply(
            _ intent: SurfaceIntent,
            pageRows: Int
        ) -> SurfaceEvent? {
            if isEditingQuery {
                return applyWhileEditing(intent)
            }

            switch intent {
            case .find:
                isEditingQuery = true
                return .changed

            case .cancel:
                guard isFiltering else {
                    return .dismissed
                }
                filter("")
                return .changed

            case .pick(let identifier):
                return select(identifier) ? .changed : nil

            default:
                break
            }

            guard !rows.isEmpty else {
                return nil
            }

            switch intent {
            case .navigate(.horizontal(let steps)):
                var changed = false
                for _ in 0..<min(abs(steps), rows.count) {
                    let moved = steps < 0 ? collapseOrAscend() : expandOrDescend()
                    guard moved else { break }
                    changed = true
                }
                return changed ? .changed : nil

            case .navigate(let navigation):
                return move(navigation, pageRows: pageRows) ? .changed : nil

            case .collapse:
                return collapseOrAscend() ? .changed : nil

            case .expand:
                return expandOrDescend() ? .changed : nil

            case .toggle:
                guard let row = currentRow else { return nil }
                guard row.isBranch else { return .toggled(row.id) }
                return toggle(row) ? .changed : nil

            case .activate:
                guard let row = currentRow else { return nil }
                guard row.isBranch else { return .activated(row.id) }
                return toggle(row) ? .changed : nil

            default:
                return nil
            }
        }

        private mutating func applyWhileEditing(
            _ intent: SurfaceIntent
        ) -> SurfaceEvent? {
            switch intent {
            case .edit(.deleteBackward) where query.isEmpty:
                isEditingQuery = false
                return .changed

            case .edit(let edit):
                guard query.apply(edit) else { return nil }
                rebuild(resettingCursor: true)
                return .changed

            case .activate,
                 .submit,
                 .focus:
                isEditingQuery = false
                return .changed

            case .cancel:
                isEditingQuery = false
                filter("")
                return .changed

            default:
                return nil
            }
        }

        private mutating func move(
            _ navigation: SurfaceIntent.Navigation,
            pageRows: Int
        ) -> Bool {
            let last = rows.count - 1
            let current = currentIndex ?? 0
            let target: Int
            switch navigation {
            case .first:
                target = 0
            case .last:
                target = last
            case .position(let index):
                target = min(max(0, index), last)
            default:
                guard let steps = navigation.verticalSteps(pageRows: pageRows) else {
                    return false
                }
                target = current + SurfaceIntent.Navigation.bounded(steps, to: rows.count)
            }
            let clamped = min(max(0, target), last)
            guard rows[clamped].id != cursor else { return false }
            cursor = rows[clamped].id
            return true
        }

        /// Collapses an expanded branch, else moves to the parent. While
        /// filtering nothing collapses; it only moves up.
        private mutating func collapseOrAscend() -> Bool {
            guard let index = currentIndex else { return false }
            let row = rows[index]
            if row.isBranch, row.isExpanded, !isFiltering {
                collapsed.insert(row.id)
                rebuild(resettingCursor: false)
                return true
            }
            guard let parent = rows[..<index].last(where: { $0.depth < row.depth }) else {
                return false
            }
            cursor = parent.id
            return true
        }

        /// Expands a collapsed branch, else moves to its first child.
        private mutating func expandOrDescend() -> Bool {
            guard let index = currentIndex else { return false }
            let row = rows[index]
            guard row.isBranch else { return false }
            if !row.isExpanded {
                collapsed.remove(row.id)
                rebuild(resettingCursor: false)
                return true
            }
            guard rows.indices.contains(index + 1), rows[index + 1].depth > row.depth else {
                return false
            }
            cursor = rows[index + 1].id
            return true
        }

        /// Flips a branch; a filter keeps it open.
        private mutating func toggle(
            _ row: Row<Item>
        ) -> Bool {
            if row.isExpanded {
                guard !isFiltering else { return false }
                collapsed.insert(row.id)
            } else {
                collapsed.remove(row.id)
            }
            rebuild(resettingCursor: false)
            return true
        }

        private mutating func rebuild(
            resettingCursor: Bool
        ) {
            var built: [Row<Item>] = []
            if isFiltering {
                let scores = matcher(
                    query.text,
                    Self.candidates(in: roots)
                )
                for (node, _) in filtered(roots, scores: scores) {
                    appendFiltered(node, depth: 0, into: &built)
                }
            } else {
                for node in roots {
                    append(node, depth: 0, into: &built)
                }
            }

            if resettingCursor || !built.contains(where: { $0.id == cursor }) {
                let fallback = resettingCursor
                    ? (built.first { !$0.isBranch } ?? built.first)
                    : built.first
                cursor = fallback?.id
            }
            rows = built
            markCurrent()
        }

        /// Flags the cursor's row; every cursor change goes through here, so
        /// a plain move (`j`, `23j`, `G`) highlights the row it lands on.
        private mutating func markCurrent() {
            for index in rows.indices {
                rows[index].isCurrent = rows[index].id == cursor
            }
        }

        private func append(
            _ node: Node<Item>,
            depth: Int,
            into rows: inout [Row<Item>]
        ) {
            let expanded = !collapsed.contains(node.id)
            rows.append(
                Row(node: node, depth: depth, isExpanded: node.isBranch && expanded, isCurrent: false)
            )
            guard expanded else { return }
            for child in node.children {
                append(child, depth: depth + 1, into: &rows)
            }
        }

        /// A filtered node: the node itself with only the children that lead to
        /// matches, unless it matches, in which case its whole subtree stays.
        private func appendFiltered(
            _ node: Node<Item>,
            depth: Int,
            into rows: inout [Row<Item>]
        ) {
            rows.append(
                Row(node: node, depth: depth, isExpanded: node.isBranch, isCurrent: false)
            )
            for child in node.children {
                appendFiltered(child, depth: depth + 1, into: &rows)
            }
        }

        /// Keeps nodes that match or lead to a match, siblings ordered by their
        /// best score (stable for ties), each with its children pruned the same
        /// way unless the node itself matches.
        private func filtered(
            _ nodes: [Node<Item>],
            scores: [SurfaceIdentifier: Int]
        ) -> [(Node<Item>, Int)] {
            let kept: [(offset: Int, node: Node<Item>, score: Int)] = nodes.enumerated().compactMap { offset, node in
                if let score = scores[node.id] {
                    return (offset, node, score)
                }
                let children = filtered(node.children, scores: scores)
                guard let best = children.map(\.1).max() else {
                    return nil
                }
                var pruned = node
                pruned.children = children.map(\.0)
                return (offset, pruned, best)
            }
            return kept
                .sorted { $0.score != $1.score ? $0.score > $1.score : $0.offset < $1.offset }
                .map { ($0.node, $0.score) }
        }

        private static func candidates(
            in nodes: [Node<Item>]
        ) -> [(id: SurfaceIdentifier, text: String)] {
            nodes.flatMap { [($0.id, $0.searchText)] + candidates(in: $0.children) }
        }

        private static func validate(
            _ roots: [Node<Item>]
        ) throws {
            var seen: Swift.Set<SurfaceIdentifier> = []
            for identifier in identifiers(in: roots) {
                guard seen.insert(identifier).inserted else {
                    throw Error.duplicateIdentifier(identifier)
                }
            }
        }

        private static func identifiers(
            in nodes: [Node<Item>]
        ) -> [SurfaceIdentifier] {
            nodes.flatMap { [$0.id] + identifiers(in: $0.children) }
        }

        private static func path(
            to identifier: SurfaceIdentifier,
            in nodes: [Node<Item>]
        ) -> [SurfaceIdentifier]? {
            for node in nodes {
                if node.id == identifier {
                    return [node.id]
                }
                if let rest = path(to: identifier, in: node.children) {
                    return [node.id] + rest
                }
            }
            return nil
        }
    }
}
