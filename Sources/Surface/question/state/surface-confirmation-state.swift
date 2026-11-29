public extension SurfaceQuestion {
    /// What one kind's state made of an intent, before the question validates it.
    enum Step:
        Sendable,
        Hashable
    {
        case changed
        /// A candidate answer; the question refines it or refuses it.
        case propose(SurfaceAnswer)
        case refuse(Error)
        case cancel
    }
}

public extension SurfaceConfirmation {
    /// The two actions as items: `confirm` and `cancel`.
    enum Action:
        String,
        Sendable,
        Hashable,
        CaseIterable
    {
        case confirm
        case cancel
    }

    /// Answering a confirmation: which of the two actions is current. Any
    /// movement or focus change flips it, in either layout (side by side or
    /// stacked); `y`/`n` bindings answer directly.
    struct State:
        Sendable,
        Hashable
    {
        public let confirmation: SurfaceConfirmation
        public private(set) var current: Action

        public init(
            _ confirmation: SurfaceConfirmation
        ) {
            self.confirmation = confirmation
            self.current = !confirmation.isDestructive && confirmation.defaultValue == true
                ? .confirm
                : .cancel
        }

        public var confirms: Bool {
            current == .confirm
        }

        public mutating func apply(
            _ intent: SurfaceIntent
        ) -> SurfaceQuestion.Step? {
            switch intent {
            case .navigate(.first):
                return set(.confirm)

            case .navigate(.last):
                return set(.cancel)

            case .navigate(.position(let index)):
                return set(index <= 0 ? .confirm : .cancel)

            case .navigate,
                 .toggle,
                 .focus(.next),
                 .focus(.previous):
                current = confirms ? .cancel : .confirm
                return .changed

            case .pick(let identifier):
                guard let action = Action(rawValue: identifier.rawValue) else {
                    return nil
                }
                return set(action)

            case .activate,
                 .submit:
                return .propose(
                    .confirmation(confirms)
                )

            case .cancel:
                return .cancel

            case .focus,
                 .expand,
                 .collapse,
                 .find,
                 .skip,
                 .edit,
                 .answer:
                return nil
            }
        }

        private mutating func set(
            _ action: Action
        ) -> SurfaceQuestion.Step? {
            guard current != action else {
                return nil
            }
            current = action
            return .changed
        }
    }
}
