public extension SurfaceQuestion {
    /// Answering a question, whatever the device: intents go to the kind's own
    /// state, and every answer, whether built up by keys or given whole by a
    /// model or by voice, passes `refine(_:)` before it is reported. A refused
    /// answer leaves the question open with the reason, and moves a form's
    /// focus to the field that needs attention.
    struct State:
        Sendable
    {
        public enum Kind:
            Sendable
        {
            case text(SurfaceTextInput.Answering)
            case choice(SurfaceChoice.State)
            case confirmation(SurfaceConfirmation.State)
            case form(SurfaceForm.State)
        }

        public let question: SurfaceQuestion
        public let requirement: Requirement
        public private(set) var kind: Kind
        /// Why the last answer was refused; cleared by the next change.
        public private(set) var refusal: Error?

        public init(
            _ question: SurfaceQuestion,
            requirement: Requirement = .required
        ) {
            self.question = question
            self.requirement = requirement
            self.refusal = nil

            switch question {
            case .text(let input):
                kind = .text(.init(input))

            case .choice(let choice):
                kind = .choice(.init(choice))

            case .confirmation(let confirmation):
                kind = .confirmation(.init(confirmation))

            case .form(let form):
                kind = .form(.init(form))
            }
        }

        /// How input should be read for the focused part of the question.
        public var context: SurfaceContext {
            switch kind {
            case .text,
                 .form:
                return .text

            case .choice(let state):
                return state.context

            case .confirmation:
                return .confirmation
            }
        }

        public mutating func apply(
            _ intent: SurfaceIntent,
            pageRows: Int = 10
        ) -> SurfaceEvent? {
            switch intent {
            case .answer(let answer):
                return settle(answer)

            case .skip:
                guard requirement == .optional else {
                    return refuse(.requiredInputCannotBeSkipped)
                }
                return .skipped

            default:
                break
            }

            let step: Step?
            switch kind {
            case .text(var state):
                step = state.apply(intent)
                kind = .text(state)

            case .choice(var state):
                step = state.apply(intent, pageRows: pageRows)
                kind = .choice(state)

            case .confirmation(var state):
                step = state.apply(intent)
                kind = .confirmation(state)

            case .form(var state):
                step = state.apply(intent)
                kind = .form(state)
            }

            switch step {
            case nil:
                return nil

            case .changed:
                refusal = nil
                return .changed

            case .propose(let answer):
                return settle(answer)

            case .refuse(let error):
                return refuse(error)

            case .cancel:
                return .dismissed
            }
        }

        /// Starts dictating into the question's text: the text answer, the
        /// custom value of a choice, or the focused form field. `false` when
        /// the question has no text to dictate into.
        public mutating func prepareForDictation() -> Bool {
            switch kind {
            case .text,
                 .form:
                return true

            case .choice(var state):
                let started = state.beginCustomValue()
                kind = .choice(state)
                return started

            case .confirmation:
                return false
            }
        }

        private mutating func settle(
            _ answer: SurfaceAnswer
        ) -> SurfaceEvent {
            do {
                let refined = try question.refine(answer)
                refusal = nil
                return .answered(refined)
            } catch let error as Error {
                return refuse(error)
            } catch {
                return refuse(.answerKindMismatch)
            }
        }

        private mutating func refuse(
            _ error: Error
        ) -> SurfaceEvent {
            refusal = error
            if case .form(var state) = kind {
                let field: String?
                if case .missingRequiredField(let id) = error {
                    field = id
                } else {
                    field = state.firstInvalidField()
                }
                if let field {
                    state.focusField(field)
                }
                kind = .form(state)
            }
            return .refused(error)
        }
    }
}
