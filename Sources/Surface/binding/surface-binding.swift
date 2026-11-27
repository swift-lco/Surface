/// Bindings map decoded input to actions and intents. They are data, resolved
/// centrally, so every target and peripheral obeys the same keys.
public enum SurfaceBinding {
    /// One step of a key sequence. `.leader` resolves against the map's
    /// configurable leader key, rather than baking Space into each binding.
    public enum Token:
        Sendable,
        Hashable
    {
        case leader
        case char(String)
        case key(SurfaceInput.Key)
    }

    /// The result of feeding one key to a `Map`.
    public struct Resolution<Action: Sendable>:
        Sendable
    {
        public let action: Action?
        /// Keys that were not part of a successful mapping, in original order.
        /// Clients forward these to their ordinary handler.
        public let replay: [SurfaceInput.Key]
        public let isPending: Bool

        public init(
            action: Action? = nil,
            replay: [SurfaceInput.Key] = [],
            isPending: Bool = false
        ) {
            self.action = action
            self.replay = replay
            self.isPending = isPending
        }
    }

    /// What a single stroke resolves to in a `Strokes` map.
    public enum Outcome<Action: Sendable>:
        Sendable
    {
        /// The stroke stands for another key.
        case key(SurfaceInput.Key)
        case action(Action)
        /// The stroke is swallowed.
        case consumed
    }
}
