import Surface
import SurfaceText
import Testing

private let choice = SurfaceElement.question(
    .init(
        id: "layout",
        prompt: "Which layout?",
        question: .choice(
            .init(options: [
                .init(id: "split", label: "Split", value: "split", preview: .preformatted("[ a | b ]")),
                .init(id: "stack", label: "Stack", value: "stack"),
            ])
        )
    )
)

private let everyKind: [SurfaceElement] = [
    .content(.prose("Some prose.")),
    .list(.init(id: "list", title: "Files", items: [.init(id: "one", title: "one.swift", detail: "12 lines")])),
    .tree(.init(id: "tree", nodes: [.init(id: "root", title: "Sources", children: [.init(id: "leaf", title: "a.swift")])])),
    .table(.init(
        id: "table",
        columns: [.init(id: "name", title: "Name"), .init(id: "size", title: "Size", alignment: .trailing)],
        rows: [.init(id: "row", cells: ["a.swift", "12"])]
    )),
    .progress(.init(title: "Indexing", completed: 3, total: 10)),
    .badge(.init("staged", tone: .warning)),
    choice,
    .actions(.init(id: "actions", actions: [
        .init(id: "delete", title: "Delete", role: .destructive),
        .init(id: "keep", title: "Keep"),
    ])),
    .card(.init(title: "Run", summary: "Waiting for approval", tone: .warning, body: [.content(.code("ls", language: "sh"))])),
    .split(.init(axis: .horizontal, children: [.content(.prose("left")), .content(.prose("right"))])),
    .tabs(.init(id: "tabs", tabs: [
        .init(id: "first", title: "First", content: [.list(.init(id: "inner", items: [.init(id: "x", title: "x")]))]),
        .init(id: "second", title: "Second", content: [.content(.prose("second tab"))]),
    ])),
]

private let document = SurfaceElement.section(.init(title: "Everything", content: everyKind))

/// A projection drawing only content and sections, to check it never sees
/// anything else.
private struct Minimal: SurfaceProjection {
    var supportedKinds: Set<SurfaceElement.Kind> { [] }

    func draw(_ element: SurfaceElement, session: SurfaceSession?) -> [SurfaceElement.Kind] {
        element.flattened.map(\.kind)
    }
}

enum ElementTests {
    static let suite = TestSuite("elements and session") {
        Test("every fallback chain ends in content or a section") { _ in
            for element in everyKind {
                var current = element
                var steps = 0
                while let simpler = current.fallback {
                    current = simpler
                    steps += 1
                    try Expect.true(steps < 5, "\(element.kind) terminates")
                }
                try Expect.true(SurfaceElement.Kind.required.contains(current.kind), "\(element.kind) ends drawable")
            }
            let kinds = Set(Minimal().project(document))
            try Expect.true(kinds.isSubset(of: SurfaceElement.Kind.required), "a minimal projection sees only required kinds")
        }

        Test("every element renders as text") { _ in
            let text = SurfaceTextProjection(width: 60)
            for element in everyKind {
                try Expect.false(text.project(element).isEmpty, "\(element.kind) renders")
            }
            let session = try SurfaceSession(document)
            let drawn = text.project(document, session: session)
            try Expect.true(drawn.contains("› 1. Split"), "the choice cursor")
            try Expect.true(drawn.contains("[ a | b ]"), "the current option's preview")
            try Expect.true(drawn.contains("[Keep]"), "a destructive action is not current")
            try Expect.true(drawn.contains("[First]"), "the selected tab")
        }

        Test("focus moves between elements, picks reach across") { _ in
            var session = try SurfaceSession(document)
            try Expect.equal(session.focused, "list", "first focusable")
            _ = session.apply(.focus(.next))
            try Expect.equal(session.focused, "tree", "tab")
            try Expect.equal(session.apply(.pick("stack")), .init(element: "layout", event: .changed), "pick an option elsewhere")
            try Expect.equal(session.context, .items, "a choice reads items")
            try Expect.equal(
                session.apply(.activate),
                .init(element: "layout", event: .answered(.choice(.option("stack")))),
                "answer"
            )
            try Expect.equal(session.apply(.pick("delete")), .init(element: "actions", event: .activated("delete")), "a pressed button activates")
        }

        Test("tabs hide unselected content from focus") { _ in
            var session = try SurfaceSession(document)
            try Expect.true(session.focus.order.contains("inner"), "first tab's list")
            _ = session.apply(.pick("tabs"))
            _ = session.apply(.navigate(.horizontal(1)))
            try Expect.equal(session.selectedTabs["tabs"], "second", "switched")
            try Expect.false(session.focus.order.contains("inner"), "hidden")
        }

        Test("state survives an update") { _ in
            var session = try SurfaceSession(document)
            _ = session.apply(.pick("stack"))
            try session.update(document)
            guard case .choice(let state)? = session.questions["layout"]?.kind else {
                throw Unexpected("no choice state")
            }
            try Expect.equal(state.currentOption?.id, "stack", "cursor kept")
        }
    }
}
