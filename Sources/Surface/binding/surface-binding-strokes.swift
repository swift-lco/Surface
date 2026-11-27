public extension SurfaceBinding {
    /// Single-stroke bindings: a key or a stroke stands for another key, an action,
    /// or nothing. A stroke without its own binding falls back to its bare key.
    struct Strokes<Action: Sendable>:
        Sendable
    {
        private var keys: [SurfaceInput.Key: Outcome<Action>]
        private var strokes: [SurfaceInput.Stroke: Outcome<Action>]

        public init(
            keys: [SurfaceInput.Key: Outcome<Action>] = [:],
            strokes: [SurfaceInput.Stroke: Outcome<Action>] = [:]
        ) {
            self.keys = keys
            self.strokes = strokes
        }

        public var isEmpty: Bool {
            keys.isEmpty && strokes.isEmpty
        }

        public mutating func remap(
            _ input: SurfaceInput.Key,
            to output: SurfaceInput.Key
        ) {
            keys[input] = .key(output)
        }

        public mutating func remap(
            _ input: SurfaceInput.Stroke,
            to output: SurfaceInput.Key
        ) {
            strokes[input] = .key(output)
        }

        public mutating func bind(
            _ input: SurfaceInput.Key,
            to action: Action
        ) {
            keys[input] = .action(action)
        }

        public mutating func bind(
            _ input: SurfaceInput.Stroke,
            to action: Action
        ) {
            strokes[input] = .action(action)
        }

        public mutating func consume(
            _ input: SurfaceInput.Key
        ) {
            keys[input] = .consumed
        }

        public mutating func consume(
            _ input: SurfaceInput.Stroke
        ) {
            strokes[input] = .consumed
        }

        @discardableResult
        public mutating func remove(
            _ input: SurfaceInput.Key
        ) -> Outcome<Action>? {
            keys.removeValue(forKey: input)
        }

        @discardableResult
        public mutating func remove(
            _ input: SurfaceInput.Stroke
        ) -> Outcome<Action>? {
            strokes.removeValue(forKey: input)
        }

        public func resolve(
            _ input: SurfaceInput.Key
        ) -> Outcome<Action>? {
            keys[input]
        }

        public func resolve(
            _ input: SurfaceInput.Stroke
        ) -> Outcome<Action>? {
            strokes[input] ?? keys[input.key]
        }

        public func resolveOrFallback(
            _ input: SurfaceInput.Key
        ) -> Outcome<Action> {
            resolve(input) ?? .key(input)
        }

        public func resolveOrFallback(
            _ input: SurfaceInput.Stroke
        ) -> Outcome<Action> {
            resolve(input) ?? .key(input.key)
        }
    }
}
