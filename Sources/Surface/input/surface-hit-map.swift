/// Where each item was drawn, so a pointer position resolves to the item under
/// it. A projection records a region per drawn item while it draws (frame cells
/// in a terminal, view frames in SwiftUI); the engine never measures anything.
public struct SurfaceHitMap:
    Sendable,
    Hashable
{
    /// A rectangle in the projection's own units, zero-based.
    public struct Region:
        Sendable,
        Hashable
    {
        public var row: Int
        public var column: Int
        public var rows: Int
        public var columns: Int

        public init(
            row: Int,
            column: Int,
            rows: Int = 1,
            columns: Int
        ) {
            self.row = row
            self.column = column
            self.rows = max(0, rows)
            self.columns = max(0, columns)
        }

        public func contains(
            _ position: SurfaceInput.Pointer.Position
        ) -> Bool {
            position.row >= row
                && position.row < row + rows
                && position.column >= column
                && position.column < column + columns
        }
    }

    /// One drawn item.
    public struct Entry:
        Sendable,
        Hashable
    {
        public var region: Region
        public var identifier: SurfaceIdentifier
    }

    public private(set) var entries: [Entry]

    public init() {
        entries = []
    }

    public mutating func record(
        _ identifier: SurfaceIdentifier,
        at region: Region
    ) {
        entries.append(
            Entry(
                region: region,
                identifier: identifier
            )
        )
    }

    public mutating func removeAll() {
        entries.removeAll()
    }

    /// The item drawn under `position`; the last one recorded wins where
    /// regions overlap, as later drawing covers earlier drawing.
    public func identifier(
        at position: SurfaceInput.Pointer.Position
    ) -> SurfaceIdentifier? {
        entries.last { $0.region.contains(position) }?.identifier
    }
}
