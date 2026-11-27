public extension SurfaceBinding {
    /// The counted navigation grammar for views that are not editors: counts, `gg`,
    /// `G`, `h j k l`, `ctrl-d ctrl-u ctrl-f ctrl-b`. Every other key is `.unhandled`
    /// and clears a pending sequence, so a view's own keys (`y`, `q`, Enter) are never
    /// multiplied or swallowed. Arrows, Home/End and PgUp/PgDn stay with the view.
    /// Pending counts do not time out.
    struct Navigation:
        Sendable,
        Codable,
        Hashable
    {
        public enum Result:
            Sendable,
            Codable,
            Hashable
        {
            /// A count or `g` prefix is pending; show `pendingText`.
            case pending
            case navigate(SurfaceIntent.Navigation)
            /// Escape cancelled a pending sequence.
            case cancelled
            /// Not navigation; the view handles the key itself.
            case unhandled
        }

        private var count: Int?
        private var awaitsSecondG: Bool

        public init() {
            count = nil
            awaitsSecondG = false
        }

        public var isPending: Bool {
            count != nil || awaitsSecondG
        }

        /// The typed prefix while a sequence is pending, such as `23` or `g`.
        public var pendingText: String? {
            guard isPending else {
                return nil
            }

            return (count.map(String.init) ?? "")
                + (awaitsSecondG ? "g" : "")
        }

        /// Call on focus, view or mode changes so a count cannot leak.
        public mutating func reset() {
            count = nil
            awaitsSecondG = false
        }

        public mutating func handle(
            _ stroke: SurfaceInput.Stroke
        ) -> Result {
            handle(
                stroke.chord
            )
        }

        public mutating func handle(
            _ key: SurfaceInput.Key
        ) -> Result {
            switch key {
            case .escape:
                guard isPending else {
                    return .unhandled
                }

                reset()
                return .cancelled

            case .control("D"):
                return finish(
                    .halfPage(steps)
                )

            case .control("U"):
                return finish(
                    .halfPage(-steps)
                )

            case .control("F"):
                return finish(
                    .page(steps)
                )

            case .control("B"):
                return finish(
                    .page(-steps)
                )

            case .char(let character):
                return handle(
                    character: character
                )

            default:
                reset()
                return .unhandled
            }
        }

        private mutating func handle(
            character: String
        ) -> Result {
            if awaitsSecondG {
                guard character == "g" else {
                    reset()
                    return .unhandled
                }

                return finish(
                    absolute(
                        or: .first
                    )
                )
            }

            switch character {
            case "1", "2", "3", "4", "5", "6", "7", "8", "9":
                append(
                    digit: Int(character) ?? 0
                )
                return .pending

            // A leading 0 belongs to the view; after digits it extends the count.
            case "0":
                guard count != nil else {
                    reset()
                    return .unhandled
                }

                append(
                    digit: 0
                )
                return .pending

            case "g":
                awaitsSecondG = true
                return .pending

            case "G":
                return finish(
                    absolute(
                        or: .last
                    )
                )

            case "j":
                return finish(
                    .vertical(steps)
                )

            case "k":
                return finish(
                    .vertical(-steps)
                )

            case "l":
                return finish(
                    .horizontal(steps)
                )

            case "h":
                return finish(
                    .horizontal(-steps)
                )

            default:
                reset()
                return .unhandled
            }
        }

        /// The pending count, at least one.
        private var steps: Int {
            max(
                1,
                count ?? 1
            )
        }

        /// `23G` and `23gg` go to the 23rd item (zero-based 22); without a count,
        /// `fallback`.
        private func absolute(
            or fallback: SurfaceIntent.Navigation
        ) -> SurfaceIntent.Navigation {
            guard let count else {
                return fallback
            }

            return .position(
                max(0, count - 1)
            )
        }

        private mutating func append(
            digit: Int
        ) {
            let current = count ?? 0
            let (
                shifted,
                shiftOverflow
            ) = current.multipliedReportingOverflow(
                by: 10
            )
            let (
                sum,
                sumOverflow
            ) = shifted.addingReportingOverflow(
                digit
            )

            count = shiftOverflow || sumOverflow
                ? Int.max
                : sum
        }

        private mutating func finish(
            _ navigation: SurfaceIntent.Navigation
        ) -> Result {
            reset()
            return .navigate(
                navigation
            )
        }
    }
}
