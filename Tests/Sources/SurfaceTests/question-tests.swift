import Foundation
import Surface
import Testing

private func options(
    _ ids: String...
) -> [SurfaceChoice.Option] {
    ids.map { id in
        .init(
            id: id,
            label: id.uppercased(),
            value: id
        )
    }
}

private func roundTrip<Value: Codable>(
    _ value: Value
) throws -> Value {
    try JSONDecoder().decode(
        Value.self,
        from: JSONEncoder().encode(value)
    )
}

private func throwsError(
    _ expected: SurfaceQuestion.Error,
    _ body: () throws -> Void
) -> Bool {
    do {
        try body()
        return false
    } catch let error as SurfaceQuestion.Error {
        return error == expected
    } catch {
        return false
    }
}

enum QuestionTests {
    static let suite = TestSuite("questions") {
        Test("one: exactly one option or an allowed custom value") { _ in
            let question = SurfaceQuestion.choice(
                .init(
                    options: options("a", "b"),
                    allowsCustomValue: true
                )
            )
            try question.validate()

            try Expect.equal(
                try question.refine(.choice(.option(" b "))),
                .choice(.option("b")),
                "trimmed option"
            )
            try Expect.equal(
                try question.refine(.choice(.custom(" other "))),
                .choice(.custom("other")),
                "custom value"
            )
            try Expect.true(
                throwsError(.tooFewSelections(1)) {
                    _ = try question.refine(.choice(.init()))
                },
                "nothing selected"
            )
            try Expect.true(
                throwsError(.tooManySelections(1)) {
                    _ = try question.refine(.choice(.init(selected: ["a", "b"])))
                },
                "two selected"
            )
            try Expect.true(
                throwsError(.unknownChoiceID("z")) {
                    _ = try question.refine(.choice(.option("z")))
                },
                "unknown option"
            )
        }

        Test("many: bounds, de-duplication and option order") { _ in
            let question = SurfaceQuestion.choice(
                .init(
                    options: options("a", "b", "c"),
                    rule: .many,
                    minimum: 1,
                    maximum: 2
                )
            )
            try question.validate()

            try Expect.equal(
                try question.refine(.choice(.init(selected: ["c", "a", "c"]))),
                .choice(.init(selected: ["a", "c"])),
                "option order, duplicates dropped"
            )
            try Expect.true(
                throwsError(.tooFewSelections(1)) {
                    _ = try question.refine(.choice(.init()))
                },
                "below minimum"
            )
            try Expect.true(
                throwsError(.tooManySelections(2)) {
                    _ = try question.refine(.choice(.init(selected: ["a", "b", "c"])))
                },
                "above maximum"
            )
            try Expect.true(
                throwsError(.customValueNotAllowed) {
                    _ = try question.refine(.choice(.custom("x")))
                },
                "no custom values for many"
            )
        }

        Test("malformed choices are rejected") { _ in
            try Expect.true(
                throwsError(.emptyChoices) {
                    try SurfaceQuestion.choice(.init(options: [])).validate()
                },
                "no options"
            )
            try Expect.true(
                throwsError(.duplicateChoiceID("a")) {
                    try SurfaceQuestion.choice(.init(options: options("a", "a"))).validate()
                },
                "duplicate option"
            )
            try Expect.true(
                throwsError(.invalidSelectionBounds(minimum: 1, maximum: 2)) {
                    try SurfaceQuestion.choice(
                        .init(options: options("a", "b"), rule: .one, maximum: 2)
                    ).validate()
                },
                "bounds on rule one"
            )
            try Expect.true(
                throwsError(.customValueNotAllowed) {
                    try SurfaceQuestion.choice(
                        .init(options: options("a"), rule: .many, allowsCustomValue: true)
                    ).validate()
                },
                "custom values on rule many"
            )
            try Expect.true(
                throwsError(.tooManySelections(1)) {
                    try SurfaceQuestion.choice(
                        .init(options: options("a", "b"), defaults: ["a", "b"])
                    ).validate()
                },
                "two defaults on rule one"
            )
        }

        Test("form fills defaults and requires required fields") { _ in
            let question = SurfaceQuestion.form(
                .init(
                    fields: [
                        .init(id: "name", label: "Name"),
                        .init(id: "note", label: "Note", requirement: .optional),
                        .init(id: "city", label: "City", defaultText: "Example"),
                    ]
                )
            )
            try question.validate()

            try Expect.equal(
                try question.refine(.form(.init(values: ["name": " Someone "]))),
                .form(.init(values: ["name": "Someone", "city": "Example"])),
                "trimmed, default filled, optional omitted"
            )
            try Expect.equal(
                try question.refine(.form(.init(values: ["name": "Someone", "note": " "]))),
                .form(.init(values: ["name": "Someone", "note": "", "city": "Example"])),
                "an included optional field may be empty"
            )
            try Expect.true(
                throwsError(.missingRequiredField("name")) {
                    _ = try question.refine(.form(.init(values: [:])))
                },
                "required field missing"
            )
        }

        Test("answers must match the question's kind") { _ in
            try Expect.true(
                throwsError(.answerKindMismatch) {
                    _ = try SurfaceQuestion.text(.init()).refine(.confirmation(true))
                },
                "confirmation for text"
            )
        }

        Test("wire shape round-trips") { _ in
            let question = SurfaceQuestion.choice(
                .init(
                    options: options("a", "b"),
                    rule: .many,
                    defaults: ["a"],
                    maximum: 2
                )
            )
            try Expect.equal(try roundTrip(question), question, "question")

            let json = String(
                decoding: try JSONEncoder().encode(question),
                as: UTF8.self
            )
            try Expect.true(json.contains("\"kind\":\"choice\""), "kind is choice")
            try Expect.true(json.contains("\"rule\":\"many\""), "rule is encoded")

            let minimal = try JSONDecoder().decode(
                SurfaceQuestion.self,
                from: Data(#"{"kind":"choice","choice":{"options":[{"id":"a","label":"A","value":"a","isDefault":false,"isDestructive":false,"metadata":{}}]}}"#.utf8)
            )
            try Expect.equal(
                minimal,
                .choice(.init(options: options("a"))),
                "rule defaults to one"
            )

            let answer = SurfaceAnswer.choice(.init(selected: ["a", "b"]))
            try Expect.equal(try roundTrip(answer), answer, "answer")

            let bare = try JSONDecoder().decode(
                SurfaceQuestion.self,
                from: Data(#"{"kind":"choice","choice":{"options":[{"id":"a","label":"A","value":"a"}]}}"#.utf8)
            )
            try Expect.equal(bare, minimal, "option flags and metadata default")

            let custom = try JSONDecoder().decode(
                SurfaceAnswer.self,
                from: Data(#"{"kind":"choice","choice":{"custom":"other"}}"#.utf8)
            )
            try Expect.equal(custom, .choice(.custom("other")), "selected defaults to empty")
        }
    }
}
