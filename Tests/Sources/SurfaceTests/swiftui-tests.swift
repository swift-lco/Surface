#if canImport(SwiftUI)
import Surface
import SurfaceSwiftUI
import SwiftUI
import Testing

enum SwiftUITests {
    static let suite = TestSuite("swiftui projection") {
        Test("question views build for every kind") { _ in
            await buildEveryKind()
        }
    }

    @MainActor
    private static func buildEveryKind() {
        let questions: [SurfaceQuestion] = [
            .text(.init(multiline: true)),
            .choice(.init(options: [.init(id: "a", label: "A", value: "a", preview: .diff("+new"))], allowsCustomValue: true)),
            .choice(.init(options: [.init(id: "a", label: "A", value: "a")], rule: .many)),
            .confirmation(.init(isDestructive: true)),
            .form(.init(fields: [.init(id: "name", label: "Name"), .init(id: "note", label: "Note", requirement: .optional)])),
        ]
        for question in questions {
            var state = SurfaceQuestion.State(question, requirement: .optional)
            let view = SurfaceQuestionView(
                state: Binding(get: { state }, set: { state = $0 }),
                onEvent: { _ in }
            )
            _ = view.body
        }
        _ = SurfaceContentView(.code("let x = 1", language: "swift")).body
        _ = SurfaceCardView(
            .init(title: "Approve?", summary: "A write", tone: .warning, actions: .init(id: "actions", actions: [
                .init(id: "approve", title: "Approve", detail: "Run it", role: .primary),
                .init(id: "discard", title: "Discard", role: .destructive),
            ])),
            onAction: { _ in }
        ).body
    }
}
#endif
