public extension SurfaceInput {
    /// Where input comes from. Bindings are grouped by device, so a platform
    /// turns a whole peripheral's bindings on or off (no pointer bindings in a
    /// terminal without mouse reporting, no keyboard shortcuts on a phone).
    enum Device:
        String,
        Sendable,
        Codable,
        Hashable,
        CaseIterable
    {
        case keyboard
        case pointer
        case touch
        case voice
        /// A model or a script answering through the same intents.
        case model
    }

    /// The device this event came from.
    var device: Device {
        switch self {
        case .key,
             .stroke,
             .paste:
            return .keyboard

        case .pointer:
            return .pointer
        }
    }
}
