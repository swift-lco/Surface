public extension SurfaceForm {
    /// Filling in a form: one text state per field, the focused field, and which
    /// optional fields are included in the answer. A required field is always
    /// included; an optional one once it has a default or is edited.
    struct State:
        Sendable,
        Hashable
    {
        public let form: SurfaceForm
        public private(set) var fields: [String: SurfaceTextInput.State]
        public private(set) var included: Swift.Set<String>
        public private(set) var focus: SurfaceFocus.Ring<String>

        public init(
            _ form: SurfaceForm
        ) {
            self.form = form
            var fields: [String: SurfaceTextInput.State] = [:]
            var included: Swift.Set<String> = []
            for field in form.fields {
                fields[field.id] = SurfaceTextInput.State(
                    text: field.defaultText ?? ""
                )
                if field.requirement == .required || field.defaultText != nil {
                    included.insert(field.id)
                }
            }
            self.fields = fields
            self.included = included
            self.focus = SurfaceFocus.Ring(
                order: form.fields.map(\.id)
            )
        }

        public var focusedField: Field? {
            focus.focused.flatMap { id in
                form.fields.first { $0.id == id }
            }
        }

        public func text(
            of fieldIdentifier: String
        ) -> String {
            fields[fieldIdentifier]?.text ?? ""
        }

        /// The answer as it stands: every included field's text.
        public var answer: Answer {
            var values: [String: String] = [:]
            for field in form.fields where included.contains(field.id) {
                values[field.id] = text(of: field.id)
            }
            return Answer(
                values: values
            )
        }

        public mutating func apply(
            _ intent: SurfaceIntent
        ) -> SurfaceQuestion.Step? {
            switch intent {
            case .edit(let edit):
                guard let id = focus.focused,
                      fields[id]?.apply(edit) == true
                else {
                    return nil
                }
                included.insert(id)
                return .changed

            case .activate:
                // Enter adds a line to a multiline field and moves on from a
                // single-line one; submitting is its own intent.
                guard let field = focusedField else {
                    return nil
                }
                if field.multiline {
                    return apply(.edit(.insert("\n")))
                }
                return focus.moveNext() ? .changed : nil

            case .focus(.next),
                 .navigate(.vertical(1)):
                return focus.moveNext() ? .changed : nil

            case .focus(.previous),
                 .navigate(.vertical(-1)):
                return focus.movePrevious() ? .changed : nil

            case .pick(let identifier):
                return focusField(identifier.rawValue) ? .changed : nil

            case .toggle:
                guard let field = focusedField else {
                    return nil
                }
                guard field.requirement == .optional else {
                    return .refuse(.missingRequiredField(field.id))
                }
                if included.contains(field.id) {
                    included.remove(field.id)
                } else {
                    included.insert(field.id)
                }
                return .changed

            case .submit:
                return .propose(
                    .form(answer)
                )

            case .cancel:
                return .cancel

            case .navigate,
                 .focus,
                 .expand,
                 .collapse,
                 .find,
                 .skip,
                 .answer:
                return nil
            }
        }

        /// Moves focus to a field; `false` when it is unknown or already focused.
        @discardableResult
        public mutating func focusField(
            _ fieldIdentifier: String
        ) -> Bool {
            guard focus.focused != fieldIdentifier else {
                return false
            }
            return focus.focus(fieldIdentifier)
        }

        /// The first field, in form order, that keeps the answer from validating.
        public func firstInvalidField() -> String? {
            for field in form.fields {
                guard included.contains(field.id) else {
                    if field.requirement == .required {
                        return field.id
                    }
                    continue
                }
                do {
                    _ = try SurfaceQuestion.form(
                        SurfaceForm(fields: [field])
                    ).refine(
                        .form(.init(values: [field.id: text(of: field.id)]))
                    )
                } catch {
                    return field.id
                }
            }
            return nil
        }
    }
}

public extension SurfaceTextInput {
    /// Answering a text question: Enter submits a single-line answer and adds
    /// a line to a multiline one.
    struct Answering:
        Sendable,
        Hashable
    {
        public let input: SurfaceTextInput
        public private(set) var state: State

        public init(
            _ input: SurfaceTextInput
        ) {
            self.input = input
            self.state = State(
                text: input.defaultText ?? ""
            )
        }

        public mutating func apply(
            _ intent: SurfaceIntent
        ) -> SurfaceQuestion.Step? {
            switch intent {
            case .edit(let edit):
                return state.apply(edit) ? .changed : nil

            case .activate where input.multiline:
                return state.apply(.insert("\n")) ? .changed : nil

            case .activate,
                 .submit:
                return .propose(
                    .text(state.text)
                )

            case .cancel:
                return .cancel

            default:
                return nil
            }
        }
    }
}
