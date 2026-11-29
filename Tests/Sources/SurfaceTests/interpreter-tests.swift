import Surface
import Testing

private func key(
    _ key: SurfaceInput.Key
) -> SurfaceInput {
    .key(key)
}

enum InterpreterTests {
    static let suite = TestSuite("interpreters") {
        Test("the standard table reads keys per context") { _ in
            var table = SurfaceBinding.Table.standard
            try Expect.equal(table.interpret(key(.char("j")), in: .items, at: 0), .intent(.navigate(.vertical(1))), "j moves in a list")
            try Expect.equal(table.interpret(key(.char("j")), in: .text, at: 0), .intent(.edit(.insert("j"))), "j types in a field")
            try Expect.equal(table.interpret(key(.enter), in: .text, at: 0), .intent(.activate), "enter activates")
            try Expect.equal(
                table.interpret(.stroke(.init(key: .enter, modifiers: .control)), in: .text, at: 0),
                .intent(.submit),
                "ctrl-enter submits"
            )
            try Expect.equal(
                table.interpret(.stroke(.init(key: .char("n"), modifiers: .control)), in: .items, at: 0),
                .intent(.navigate(.vertical(1))),
                "a control stroke folds into its chord"
            )
            try Expect.equal(table.interpret(key(.char("y")), in: .confirmation, at: 0), .intent(.answer(.confirmation(true))), "y answers yes")
            try Expect.equal(table.interpret(key(.char("y")), in: .items, at: 0), .passthrough, "y is unbound in a list")
            try Expect.equal(table.interpret(.paste("abc"), in: .text, at: 0), .intent(.edit(.insert("abc"))), "paste types")
        }

        Test("groups and devices switch off") { _ in
            var table = SurfaceBinding.Table.standard
            table.disabledGroups = [.vim]
            try Expect.equal(table.interpret(key(.char("j")), in: .items, at: 0), .passthrough, "vim keys off")
            try Expect.equal(table.interpret(key(.down), in: .items, at: 0), .intent(.navigate(.vertical(1))), "arrows stay")

            table.disabledDevices = [.pointer]
            try Expect.equal(
                table.interpret(.pointer(.init(kind: .scrollDown, row: 0, column: 0)), in: .items, at: 0),
                .passthrough,
                "pointer off"
            )
            try Expect.equal(table.interpret(phrase: " Next ", in: .items), .intent(.navigate(.vertical(1))), "voice stays on")
            table.disabledDevices = [.voice]
            try Expect.equal(table.interpret(phrase: "next", in: .items), .passthrough, "voice off")
        }

        Test("a later binding overrides, unbind removes") { _ in
            var table = SurfaceBinding.Table.standard
            table.bind(.key(.char("j")), to: .submit, in: [.items], group: "app")
            try Expect.equal(table.interpret(key(.char("j")), in: .items, at: 0), .intent(.submit), "override")
            table.unbind(.key(.char("j")))
            try Expect.equal(table.interpret(key(.char("j")), in: .items, at: 0), .passthrough, "unbound")
        }

        Test("a pointer press picks what was drawn under it") { _ in
            var table = SurfaceBinding.Table.standard
            table.hits.record("b", at: .init(row: 2, column: 0, columns: 10))
            try Expect.equal(
                table.interpret(.pointer(.init(kind: .press, row: 2, column: 4)), in: .items, at: 0),
                .intent(.pick("b")),
                "hit"
            )
            try Expect.equal(
                table.interpret(.pointer(.init(kind: .press, row: 5, column: 4)), in: .items, at: 0),
                .consumed,
                "miss"
            )
        }

        Test("a chain keeps a pending count in its grammar") { _ in
            var chain = SurfaceBinding.Chain([
                SurfaceBinding.Navigation(),
                SurfaceBinding.Table.standard,
            ])
            try Expect.equal(chain.interpret(key(.char("3")), in: .items, at: 0), .pending(display: "3"), "count pending")
            try Expect.equal(chain.interpret(key(.char("j")), in: .items, at: 0), .intent(.navigate(.vertical(3))), "3j")
            try Expect.equal(chain.interpret(key(.enter), in: .items, at: 0), .intent(.activate), "falls through to the table")
            try Expect.equal(chain.interpret(key(.char("3")), in: .text, at: 0), .intent(.edit(.insert("3"))), "digits type in text")
        }
    }
}
