import Surface
import Testing

private let options: [SurfaceChoice.Option] = [
    .init(id: "a", label: "A", value: "a", preview: .preformatted("[ A ]")),
    .init(id: "b", label: "B", value: "b"),
    .init(id: "c", label: "C", value: "c"),
]

/// Feeds inputs through the standard table into a question, as a front end does.
private func drive(
    _ state: inout SurfaceQuestion.State,
    _ inputs: [SurfaceInput],
    table: SurfaceBinding.Table = .standard
) -> SurfaceEvent? {
    var table = table
    var last: SurfaceEvent?
    for input in inputs {
        guard case .intents(let intents) = table.interpret(input, in: state.context, at: 0) else {
            continue
        }
        for intent in intents {
            last = state.apply(intent) ?? last
        }
    }
    return last
}

enum QuestionStateTests {
    static let suite = TestSuite("question state") {
        Test("every device gives the same answer") { _ in
            let question = SurfaceQuestion.choice(.init(options: options))
            let expected = SurfaceEvent.answered(.choice(.option("b")))

            var keys = SurfaceQuestion.State(question)
            try Expect.equal(drive(&keys, [.key(.char("j")), .key(.enter)]), expected, "keys")

            var table = SurfaceBinding.Table.standard
            table.hits.record("b", at: .init(row: 1, column: 0, columns: 5))
            var pointer = SurfaceQuestion.State(question)
            try Expect.equal(
                drive(&pointer, [.pointer(.init(kind: .press, row: 1, column: 2)), .key(.enter)], table: table),
                expected,
                "pointer"
            )

            var voice = SurfaceQuestion.State(question)
            var spokenEvent: SurfaceEvent?
            for phrase in ["next", "choose"] {
                if case .intents(let intents) = table.interpret(phrase: phrase, in: voice.context) {
                    for intent in intents { spokenEvent = voice.apply(intent) ?? spokenEvent }
                }
            }
            try Expect.equal(spokenEvent, expected, "voice")
            var spoken = SurfaceQuestion.State(question)
            _ = spoken.apply(.pick("b"))
            try Expect.equal(spoken.apply(.activate), expected, "voice by name")

            var model = SurfaceQuestion.State(question)
            try Expect.equal(model.apply(.answer(.choice(.option(" b ")))), expected, "model, normalized")
        }

        Test("the current option's preview") { _ in
            var state = SurfaceQuestion.State(.choice(.init(options: options)))
            guard case .choice(let first) = state.kind else { throw Unexpected("kind") }
            try Expect.equal(first.preview, .preformatted("[ A ]"), "first option previews")
            _ = state.apply(.navigate(.vertical(1)))
            guard case .choice(let second) = state.kind else { throw Unexpected("kind") }
            try Expect.isNil(second.preview, "second option has none")
        }

        Test("many enforces its bounds on answering") { _ in
            var state = SurfaceQuestion.State(
                .choice(.init(options: options, rule: .many, minimum: 1, maximum: 2))
            )
            try Expect.equal(state.apply(.submit), .refused(.tooFewSelections(1)), "minimum")
            try Expect.equal(state.refusal, .tooFewSelections(1), "reason kept")
            _ = state.apply(.toggle)
            _ = state.apply(.navigate(.vertical(1)))
            _ = state.apply(.toggle)
            _ = state.apply(.navigate(.vertical(1)))
            try Expect.equal(state.apply(.toggle), .refused(.tooManySelections(2)), "maximum")
            try Expect.equal(state.apply(.activate), .answered(.choice(.init(selected: ["a", "b"]))), "answer")
        }

        Test("a custom value is typed on its own row") { _ in
            var state = SurfaceQuestion.State(
                .choice(.init(options: options, allowsCustomValue: true))
            )
            _ = drive(&state, [.key(.end), .key(.enter)])
            try Expect.equal(state.context, .text, "typing")
            let answer = drive(&state, [.paste("other"), .key(.enter)])
            try Expect.equal(answer, .answered(.choice(.custom("other"))), "custom")
        }

        Test("a destructive confirmation starts on cancel") { _ in
            var state = SurfaceQuestion.State(
                .confirmation(.init(defaultValue: true, confirmLabel: "Delete", isDestructive: true))
            )
            try Expect.equal(state.apply(.activate), .answered(.confirmation(false)), "enter cancels")
            var safe = SurfaceQuestion.State(.confirmation(.init(defaultValue: true)))
            try Expect.equal(safe.apply(.activate), .answered(.confirmation(true)), "default kept")
            try Expect.equal(drive(&state, [.key(.char("y"))]), .answered(.confirmation(true)), "y confirms")
            try Expect.equal(drive(&state, [.key(.escape)]), .dismissed, "escape dismisses")
        }

        Test("a form focuses the field that fails") { _ in
            var state = SurfaceQuestion.State(
                .form(.init(fields: [
                    .init(id: "name", label: "Name"),
                    .init(id: "note", label: "Note", requirement: .optional),
                    .init(id: "code", label: "Code", constraint: .init(minimumLength: 3)),
                ]))
            )
            _ = drive(&state, [.paste("Someone"), .key(.enter), .key(.enter), .paste("ab")])
            try Expect.equal(drive(&state, [.key(.tab)]), .changed, "focus wraps")
            try Expect.equal(state.apply(.submit), .refused(.textTooShort(3)), "code too short")
            guard case .form(let form) = state.kind else { throw Unexpected("kind") }
            try Expect.equal(form.focusedField?.id, "code", "focus on the failing field")
            try Expect.equal(form.included.contains("note"), false, "untouched optional field omitted")

            _ = state.apply(.edit(.insert("c")))
            try Expect.equal(
                state.apply(.submit),
                .answered(.form(.init(values: ["name": "Someone", "code": "abc"]))),
                "answer"
            )
        }

        Test("word motions and deletions") { _ in
            var state = SurfaceTextInput.State(text: "alpha beta  gamma", cursorOffset: 0)
            state.apply(.moveWordForward)
            try Expect.equal(state.cursorOffset, 6, "next word")
            state.apply(.moveWordForward)
            try Expect.equal(state.cursorOffset, 12, "skips repeated spaces")
            state.apply(.moveWordBackward)
            try Expect.equal(state.cursorOffset, 6, "previous word")
            state.apply(.deleteWordForward)
            try Expect.equal(state.text, "alpha gamma", "delete word")
            state.apply(.deleteToEnd)
            try Expect.equal(state.text, "alpha ", "delete to end")
        }

        Test("skip only when optional") { _ in
            var required = SurfaceQuestion.State(.text(.init()))
            try Expect.equal(required.apply(.skip), .refused(.requiredInputCannotBeSkipped), "required")
            var optional = SurfaceQuestion.State(.text(.init()), requirement: .optional)
            try Expect.equal(optional.apply(.skip), .skipped, "optional")
        }
    }
}
