import Surface
import Testing

private func node(
    _ id: String,
    _ children: [SurfaceTree.Node<String>] = []
) -> SurfaceTree.Node<String> {
    .init(
        id: SurfaceIdentifier(id),
        item: id,
        searchText: id,
        children: children
    )
}

private let sample = [
    node("sources", [
        node("alpha.swift"),
        node("beta.swift"),
    ]),
    node("tests", [
        node("alpha-tests.swift"),
    ]),
]

private func ids(
    _ state: SurfaceTree.State<String>
) -> [String] {
    state.rows.map(\.id.rawValue)
}

enum TreeStateTests {
    static let suite = TestSuite("tree state") {
        Test("expand, collapse, parent and first child") { _ in
            var state = try SurfaceTree.State(roots: sample)
            try Expect.equal(ids(state).count, 5, "starts expanded")
            _ = state.apply(.collapse, pageRows: 10)
            try Expect.equal(ids(state), ["sources", "tests", "alpha-tests.swift"], "collapsed")
            _ = state.apply(.expand, pageRows: 10)
            _ = state.apply(.expand, pageRows: 10)
            try Expect.equal(state.cursor, "alpha.swift", "expand on an open branch descends")
            _ = state.apply(.collapse, pageRows: 10)
            try Expect.equal(state.cursor, "sources", "collapse on a leaf ascends")
            try Expect.equal(state.apply(.navigate(.horizontal(-1)), pageRows: 10), .changed, "h collapses")
        }

        Test("leaves activate and toggle") { _ in
            var state = try SurfaceTree.State(roots: sample)
            _ = state.apply(.navigate(.vertical(1)), pageRows: 10)
            try Expect.equal(state.apply(.activate, pageRows: 10), .activated("alpha.swift"), "activate")
            try Expect.equal(state.apply(.toggle, pageRows: 10), .toggled("alpha.swift"), "toggle")
            try Expect.equal(state.apply(.navigate(.last), pageRows: 10), .changed, "last")
            try Expect.equal(state.cursor, "alpha-tests.swift", "at the end")
        }

        Test("the current row follows every cursor move") { _ in
            var state = try SurfaceTree.State(roots: sample)
            let current = { (state: SurfaceTree.State<String>) in
                state.rows.filter(\.isCurrent).map(\.id.rawValue)
            }
            try Expect.equal(current(state), ["sources"], "initial")
            _ = state.apply(.navigate(.vertical(3)), pageRows: 10)
            try Expect.equal(current(state), ["tests"], "counted move")
            _ = state.apply(.navigate(.last), pageRows: 10)
            try Expect.equal(current(state), ["alpha-tests.swift"], "last")
            _ = state.apply(.navigate(.first), pageRows: 10)
            try Expect.equal(current(state), ["sources"], "first")
            _ = state.apply(.expand, pageRows: 10)
            try Expect.equal(current(state), ["alpha.swift"], "descend")
            _ = state.apply(.collapse, pageRows: 10)
            try Expect.equal(current(state), ["sources"], "ascend")
            state.select("beta.swift")
            try Expect.equal(current(state), ["beta.swift"], "select")
        }

        Test("filtering keeps paths to matches and ranks them") { _ in
            var state = try SurfaceTree.State(roots: sample)
            _ = state.apply(.navigate(.vertical(1)), pageRows: 10)
            _ = state.apply(.collapse, pageRows: 10)
            _ = state.apply(.collapse, pageRows: 10)
            try Expect.equal(state.apply(.find, pageRows: 10), .changed, "find")
            try Expect.equal(state.context, .text, "typing the filter")
            for character in "beta" {
                _ = state.apply(.edit(.insert(String(character))), pageRows: 10)
            }
            try Expect.equal(ids(state), ["sources", "beta.swift"], "only the path to the match")
            try Expect.equal(state.cursor, "beta.swift", "cursor on the first match")
            _ = state.apply(.activate, pageRows: 10)
            try Expect.equal(state.isEditingQuery, false, "enter keeps the filter")
            try Expect.equal(state.apply(.cancel, pageRows: 10), .changed, "escape clears it")
            try Expect.equal(ids(state), ["sources", "tests", "alpha-tests.swift"], "user's collapse kept")
            try Expect.equal(state.apply(.cancel, pageRows: 10), .dismissed, "then dismisses")
        }

        Test("updates keep the cursor and drop stale state") { _ in
            var state = try SurfaceTree.State(roots: sample)
            try Expect.true(state.select("beta.swift"), "select")
            try state.update(roots: [node("sources", [node("beta.swift")])])
            try Expect.equal(state.cursor, "beta.swift", "kept")
            try state.update(roots: [node("other")])
            try Expect.equal(state.cursor, "other", "first row when gone")
            do {
                try state.update(roots: [node("x"), node("x")])
                throw Unexpected("duplicates accepted")
            } catch SurfaceTree.Error.duplicateIdentifier(let id) {
                try Expect.equal(id, "x", "duplicate")
            }
        }

        Test("select reveals a collapsed node") { _ in
            var state = try SurfaceTree.State(roots: sample)
            _ = state.apply(.collapse, pageRows: 10)
            try Expect.true(state.select("beta.swift"), "revealed")
            try Expect.equal(state.ancestors(of: "beta.swift"), ["sources"], "ancestors")
        }
    }
}
