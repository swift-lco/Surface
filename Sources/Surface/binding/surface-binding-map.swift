public extension SurfaceBinding {
    /// A pure, deterministic key-sequence resolver with modes, a leader key and a
    /// timeout. Only modes with bindings intercept sequences; all other input passes
    /// through unchanged. Time is passed in, and the deadline is refreshed after each
    /// matched stroke.
    struct Map<Mode: Hashable & Sendable, Action: Sendable>:
        Sendable
    {
        private struct Binding: Sendable {
            let keys: [SurfaceInput.Key]
            let modes: Set<Mode>
            let action: Action
        }

        public let leader: SurfaceInput.Key
        public let timeout: Duration
        private var bindings: [Binding] = []
        private var pending: [SurfaceInput.Key] = []
        private var lastStrokeAt: UInt64?

        public init(
            leader: SurfaceInput.Key = .space,
            timeout: Duration = .milliseconds(750)
        ) {
            self.leader = leader
            self.timeout = timeout
        }

        public mutating func bind(
            _ sequence: [Token],
            to action: Action,
            modes: Set<Mode>
        ) {
            let keys = sequence.map { token -> SurfaceInput.Key in
                switch token {
                case .leader:
                    return leader

                case .char(let text):
                    return .char(text)

                case .key(let key):
                    return key
                }
            }

            guard !keys.isEmpty, !modes.isEmpty else {
                return
            }

            bindings.removeAll {
                $0.keys == keys && $0.modes == modes
            }
            bindings.append(
                .init(
                    keys: keys,
                    modes: modes,
                    action: action
                )
            )
        }

        public var isPending: Bool {
            !pending.isEmpty
        }

        /// Cancels a pending prefix. Call when changing focus or mode.
        @discardableResult
        public mutating func reset() -> [SurfaceInput.Key] {
            let previous = pending
            pending = []
            lastStrokeAt = nil
            return previous
        }

        /// Makes the timeout observable when no new key arrives (a UI tick).
        @discardableResult
        public mutating func expire(
            atNanoseconds now: UInt64
        ) -> [SurfaceInput.Key] {
            guard let lastStrokeAt,
                  !pending.isEmpty,
                  now >= lastStrokeAt,
                  now - lastStrokeAt >= timeoutNanoseconds
            else {
                return []
            }

            return reset()
        }

        public mutating func handle(
            _ key: SurfaceInput.Key,
            mode: Mode,
            atNanoseconds now: UInt64
        ) -> Resolution<Action> {
            let expired = expire(
                atNanoseconds: now
            )

            guard bindings.contains(where: { $0.modes.contains(mode) }) else {
                let unmatched = reset()
                return .init(
                    replay: expired + unmatched + [key]
                )
            }

            // Escape cancels the prefix without issuing an action.
            if key == .escape, !pending.isEmpty {
                _ = reset()
                return .init(
                    replay: expired
                )
            }

            let candidate = pending + [key]
            let matching = bindings.filter { binding in
                binding.modes.contains(mode)
                    && binding.keys.starts(with: candidate)
            }

            if let exact = matching.first(where: { $0.keys == candidate }) {
                _ = reset()
                return .init(
                    action: exact.action,
                    replay: expired
                )
            }

            if !matching.isEmpty {
                pending = candidate
                lastStrokeAt = now
                return .init(
                    replay: expired,
                    isPending: true
                )
            }

            let unmatched = pending
            _ = reset()

            // After a mismatch, a fresh leader can begin a new sequence at once.
            let fresh = bindings.filter {
                $0.modes.contains(mode) && $0.keys.starts(with: [key])
            }

            if let exact = fresh.first(where: { $0.keys.count == 1 }) {
                return .init(
                    action: exact.action,
                    replay: expired + unmatched
                )
            }

            if !fresh.isEmpty {
                pending = [key]
                lastStrokeAt = now
                return .init(
                    replay: expired + unmatched,
                    isPending: true
                )
            }

            return .init(
                replay: expired + unmatched + [key]
            )
        }

        private var timeoutNanoseconds: UInt64 {
            let parts = timeout.components
            let value = Double(parts.seconds) * 1_000_000_000
                + Double(parts.attoseconds) / 1_000_000_000

            guard value.isFinite, value > 0 else {
                return 0
            }

            return UInt64(
                min(
                    value,
                    Double(UInt64.max - 1)
                )
            )
        }
    }
}
