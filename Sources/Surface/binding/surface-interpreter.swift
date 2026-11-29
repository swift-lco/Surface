/// What the focused element takes input as. An interpreter reads keys
/// differently per context: `j` moves down a list but types a letter in a field.
public enum SurfaceContext:
    String,
    Sendable,
    Codable,
    Hashable,
    CaseIterable
{
    /// A list, tree or choice: a cursor over items.
    case items
    /// A yes-or-no confirmation: items, plus answering keys.
    case confirmation
    /// A text input, or a list's filter while it is being typed.
    case text
    /// Scrollable content without a cursor.
    case document
}

/// What an interpreter made of one input.
public enum SurfaceInterpretation:
    Sendable,
    Hashable
{
    /// The input completed these intents, in order (a count may complete one
    /// navigation; a macro could complete several).
    case intents([SurfaceIntent])
    /// The input started or continued a sequence (a count, `g`, a leader);
    /// `display` is the typed prefix to show, such as `23` or `g`.
    case pending(display: String?)
    /// The input was swallowed: Escape cancelling a pending sequence.
    case consumed
    /// Not this interpreter's input; the next one, or the view, gets it.
    case passthrough

    public static func intent(
        _ intent: SurfaceIntent
    ) -> Self {
        .intents(
            [intent]
        )
    }
}

/// Turns input into intents. Each grammar is one interpreter: Surface ships a
/// binding table, the counted navigation grammar and a chain of interpreters;
/// an editor grammar (Swim's) conforms from its own package. Element state only
/// applies intents, so it never knows which interpreter produced them.
public protocol SurfaceInterpreter:
    Sendable
{
    /// Feeds one input. `time` is a monotonic instant in nanoseconds, for
    /// interpreters whose pending sequences time out.
    mutating func interpret(
        _ input: SurfaceInput,
        in context: SurfaceContext,
        at time: UInt64
    ) -> SurfaceInterpretation

    /// Drops a pending sequence, on focus, view or mode changes.
    mutating func reset()
}

public extension SurfaceBinding {
    /// Interpreters tried in order; the first that does not pass an input
    /// through takes it. A pending sequence in one keeps the input there until
    /// the sequence ends, so a count is not split between grammars.
    struct Chain:
        SurfaceInterpreter
    {
        public private(set) var interpreters: [any SurfaceInterpreter]
        private var pendingIndex: Int?

        public init(
            _ interpreters: [any SurfaceInterpreter]
        ) {
            self.interpreters = interpreters
            self.pendingIndex = nil
        }

        public mutating func interpret(
            _ input: SurfaceInput,
            in context: SurfaceContext,
            at time: UInt64
        ) -> SurfaceInterpretation {
            if let index = pendingIndex {
                let result = interpreters[index].interpret(
                    input,
                    in: context,
                    at: time
                )
                if case .pending = result {
                    return result
                }
                pendingIndex = nil
                if case .passthrough = result {
                    return interpretFromStart(
                        input,
                        in: context,
                        at: time,
                        skipping: index
                    )
                }
                return result
            }

            return interpretFromStart(
                input,
                in: context,
                at: time,
                skipping: nil
            )
        }

        public mutating func reset() {
            pendingIndex = nil
            for index in interpreters.indices {
                interpreters[index].reset()
            }
        }

        private mutating func interpretFromStart(
            _ input: SurfaceInput,
            in context: SurfaceContext,
            at time: UInt64,
            skipping skipped: Int?
        ) -> SurfaceInterpretation {
            for index in interpreters.indices where index != skipped {
                let result = interpreters[index].interpret(
                    input,
                    in: context,
                    at: time
                )
                switch result {
                case .passthrough:
                    continue

                case .pending:
                    pendingIndex = index
                    return result

                case .intents,
                     .consumed:
                    return result
                }
            }
            return .passthrough
        }
    }
}

extension SurfaceBinding.Navigation:
    SurfaceInterpreter
{
    /// Counts and `g`-sequences in item and document contexts; text passes
    /// through, so typing a digit into a field is never a count.
    public mutating func interpret(
        _ input: SurfaceInput,
        in context: SurfaceContext,
        at time: UInt64
    ) -> SurfaceInterpretation {
        guard context != .text,
              let stroke = input.stroke
        else {
            return .passthrough
        }

        switch handle(stroke) {
        case .pending:
            return .pending(
                display: pendingText
            )

        case .navigate(let navigation):
            return .intent(
                .navigate(navigation)
            )

        case .cancelled:
            return .consumed

        case .unhandled:
            return .passthrough
        }
    }
}
