/// What input asks for, whatever device it came from. Bindings turn keys, pointer
/// events, voice phrases and model calls into intents; every element's state
/// applies intents only, so a choice answered by any peripheral obeys the same
/// rules.
public enum SurfaceIntent:
    Sendable,
    Codable,
    Hashable
{
    /// Move the cursor, or scroll content that has none.
    case navigate(Navigation)
    /// Move focus between the elements of a surface.
    case focus(Focus)
    /// Flip the current item: select or deselect it, expand or collapse a node.
    case toggle
    /// Open the current node.
    case expand
    /// Close the current node, or move to its parent when it is closed.
    case collapse
    /// Act on the current item: choose the option, open the node, press the button.
    case activate
    /// Finish the element: answer the choice or the form as it stands.
    case submit
    /// Dismiss without answering.
    case cancel
    /// Decline an optional question; refused when the question is required.
    case skip
    /// Start typing a filter for the list or tree.
    case find
    /// Make the named item current, as a pointer press or a spoken name does.
    case pick(SurfaceIdentifier)
    /// Edit the text of the focused text input.
    case edit(TextEdit)
    /// Answer the whole question at once (a model, a script, a voice command).
    case answer(SurfaceAnswer)
}

public extension SurfaceIntent {
    /// Focus movement between elements: tab order, and into or out of a nested
    /// element such as a form field or an overlay.
    enum Focus:
        String,
        Sendable,
        Codable,
        Hashable
    {
        case next
        case previous
        case into
        case out
    }

    /// One edit of a text input.
    enum TextEdit:
        Sendable,
        Codable,
        Hashable
    {
        case insert(String)
        case deleteBackward
        case deleteForward
        case moveLeft
        case moveRight
        case moveToStart
        case moveToEnd
        /// To the start of the next word.
        case moveWordForward
        /// To the start of this word, or of the previous one.
        case moveWordBackward
        /// From the caret to the end of the text.
        case deleteToEnd
        /// From the caret to the start of the next word.
        case deleteWordForward
        /// Replaces the whole text, with the caret at its end.
        case replace(String)
        case clear
    }
}

public extension SurfaceIntent {
    /// A view-independent navigation request: what a key or counted key sequence
    /// asks a list, tree or document to do. Each view decides its own unit (item,
    /// row, message). Counted movement clamps at the ends; it never wraps.
    enum Navigation:
        Sendable,
        Codable,
        Hashable
    {
        /// Signed steps; negative moves up.
        case vertical(Int)
        /// Signed steps; negative moves left.
        case horizontal(Int)
        case first
        case last
        /// A zero-based position, clamped to the content.
        case position(Int)
        /// Signed pages; negative moves up.
        case page(Int)
        /// Signed half pages; negative moves up.
        case halfPage(Int)

        public enum Axis:
            String,
            Sendable,
            Codable,
            Hashable
        {
            case vertical
            case horizontal
        }

        public enum Direction:
            String,
            Sendable,
            Codable,
            Hashable
        {
            case previous
            case next
        }
    }
}

public extension SurfaceIntent.Navigation {
    /// The single-key defaults for views without a count grammar.
    init?(
        key: SurfaceInput.Key
    ) {
        switch key {
        case .home:
            self = .first

        case .end:
            self = .last

        case .pageUp:
            self = .page(-1)

        case .pageDown:
            self = .page(1)

        default:
            if let direction = key.navigationDirection(
                on: .vertical
            ) {
                self = .vertical(
                    direction == .next ? 1 : -1
                )
            } else if let direction = key.navigationDirection(
                on: .horizontal
            ) {
                self = .horizontal(
                    direction == .next ? 1 : -1
                )
            } else {
                return nil
            }
        }
    }

    /// The signed step count for vertical movement, with pages expressed in
    /// `pageRows`. `nil` for absolute and horizontal commands.
    func verticalSteps(
        pageRows: Int
    ) -> Int? {
        let pageRows = max(
            1,
            pageRows
        )

        switch self {
        case .vertical(let steps):
            return steps

        case .page(let pages):
            return Self.saturatingProduct(
                pages,
                max(1, pageRows - 1)
            )

        case .halfPage(let pages):
            return Self.saturatingProduct(
                pages,
                max(1, pageRows / 2)
            )

        case .horizontal,
             .first,
             .last,
             .position:
            return nil
        }
    }

    /// `steps` limited to `limit` in either direction, so callers can add it to
    /// an index or offset without overflowing.
    static func bounded(
        _ steps: Int,
        to limit: Int
    ) -> Int {
        let limit = max(
            0,
            limit
        )

        return min(
            limit,
            max(
                -limit,
                steps
            )
        )
    }

    private static func saturatingProduct(
        _ lhs: Int,
        _ rhs: Int
    ) -> Int {
        let (
            product,
            overflow
        ) = lhs.multipliedReportingOverflow(
            by: rhs
        )

        guard overflow else {
            return product
        }

        return (lhs < 0) == (rhs < 0)
            ? Int.max
            : Int.min
    }
}

public extension SurfaceInput.Key {
    /// The default single-key navigation bindings: Ctrl-P/Ctrl-N on both axes,
    /// arrows and `k`/`j` vertically, arrows and `h`/`l` horizontally.
    func navigationDirection(
        on axis: SurfaceIntent.Navigation.Axis
    ) -> SurfaceIntent.Navigation.Direction? {
        switch self {
        case .control("P"):
            return .previous

        case .control("N"):
            return .next

        default:
            break
        }

        switch axis {
        case .vertical:
            switch self {
            case .up,
                 .char("k"):
                return .previous

            case .down,
                 .char("j"):
                return .next

            default:
                return nil
            }

        case .horizontal:
            switch self {
            case .left,
                 .char("h"):
                return .previous

            case .right,
                 .char("l"):
                return .next

            default:
                return nil
            }
        }
    }

    var isVerticalPrevious: Bool {
        navigationDirection(
            on: .vertical
        ) == .previous
    }

    var isVerticalNext: Bool {
        navigationDirection(
            on: .vertical
        ) == .next
    }

    var isHorizontalPrevious: Bool {
        navigationDirection(
            on: .horizontal
        ) == .previous
    }

    var isHorizontalNext: Bool {
        navigationDirection(
            on: .horizontal
        ) == .next
    }
}
