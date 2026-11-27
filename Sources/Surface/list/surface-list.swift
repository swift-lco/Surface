/// List behaviour: a cursor over items with enabled filtering, single and multiple
/// selection, and counted navigation. Targets draw `rows()`; they never move the
/// cursor themselves.
public enum SurfaceList {}

public extension SurfaceList {
    /// One item as a target draws it.
    struct Row<
        Item: Sendable,
        ID: Hashable & Sendable
    >:
        Sendable
    {
        public var item: Item
        public var id: ID
        public var index: Int
        public var isCurrent: Bool
        /// Always false in a single-selection list.
        public var isSelected: Bool
        public var isEnabled: Bool

        public init(
            item: Item,
            id: ID,
            index: Int,
            isCurrent: Bool,
            isSelected: Bool = false,
            isEnabled: Bool
        ) {
            self.item = item
            self.id = id
            self.index = index
            self.isCurrent = isCurrent
            self.isSelected = isSelected
            self.isEnabled = isEnabled
        }
    }
}
