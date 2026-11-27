public extension SurfaceInput {
    /// A pointer event. Positions are zero-based in the target's own units: display
    /// cells in a terminal, points in SwiftUI.
    struct Pointer:
        Sendable,
        Codable,
        Hashable
    {
        public enum Kind:
            String,
            Sendable,
            Codable,
            Hashable
        {
            case press
            case drag
            case release
            case scrollUp
            case scrollDown
        }

        public struct Position:
            Sendable,
            Codable,
            Hashable
        {
            public var row: Int
            public var column: Int

            public init(
                row: Int,
                column: Int
            ) {
                self.row = row
                self.column = column
            }
        }

        public var kind: Kind
        public var position: Position
        public var modifiers: Modifiers
        public var button: Int

        public init(
            kind: Kind,
            row: Int,
            column: Int,
            modifiers: Modifiers = [],
            button: Int = 0
        ) {
            self.kind = kind
            self.position = Position(
                row: row,
                column: column
            )
            self.modifiers = modifiers
            self.button = button
        }
    }
}
