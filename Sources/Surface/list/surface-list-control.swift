public extension SurfaceList {
    enum Event<
        ID: Hashable & Sendable
    >:
        Sendable,
        Hashable
    {
        case currentChanged(ID)
        case accepted(ID)
        case cancelRequested
    }

    struct Control<
        Item: Sendable,
        ID: Hashable & Sendable
    >:
        Sendable
    {
        public typealias IDProvider =
            @Sendable (Item) -> ID
        public typealias EnabledProvider =
            @Sendable (Item) -> Bool

        public private(set) var items: [Item]
        public private(set) var navigator: Navigator

        private let idProvider: IDProvider
        private let enabledProvider: EnabledProvider

        public init(
            items: [Item],
            currentID: ID? = nil,
            wrapMode: Navigator.WrapMode = .wrap,
            id: @escaping IDProvider,
            isEnabled: @escaping EnabledProvider = { _ in true }
        ) {
            self.items = items
            self.idProvider = id
            self.enabledProvider = isEnabled

            let selectedIndex =
                currentID
                    .flatMap { currentID in
                        items.firstIndex { item in
                            id(item) == currentID
                                && isEnabled(item)
                        }
                    }
                ?? items.firstIndex(
                    where: isEnabled
                )
                ?? 0

            self.navigator = Navigator(
                count: items.count,
                selectedIndex: selectedIndex,
                wrapMode: wrapMode
            )
        }

        public var currentIndex: Int? {
            guard
                let index = navigator.selection,
                items.indices.contains(index),
                enabledProvider(items[index])
            else {
                return nil
            }

            return index
        }

        public var currentItem: Item? {
            currentIndex.map {
                items[$0]
            }
        }

        public var currentID: ID? {
            currentItem.map(
                idProvider
            )
        }

        public func rows() -> [
            Row<Item, ID>
        ] {
            items.indices.map { index in
                let item = items[index]

                return Row(
                    item: item,
                    id: idProvider(item),
                    index: index,
                    isCurrent:
                        currentIndex == index,
                    isSelected: false,
                    isEnabled:
                        enabledProvider(item)
                )
            }
        }

        public mutating func updateItems(
            _ items: [Item],
            preservingCurrent: Bool = true
        ) {
            let previousID =
                preservingCurrent
                ? currentID
                : nil

            self.items = items
            navigator.updateCount(
                items.count
            )

            if let previousID,
               let index = items.firstIndex(
                   where: { item in
                       idProvider(item) == previousID
                           && enabledProvider(item)
                   }
               ) {
                navigator.select(
                    index
                )
                return
            }

            if let index = items.firstIndex(
                where: enabledProvider
            ) {
                navigator.select(
                    index
                )
            }
        }

        @discardableResult
        public mutating func select(
            id: ID
        ) -> Bool {
            guard let index = items.firstIndex(
                where: { item in
                    idProvider(item) == id
                        && enabledProvider(item)
                }
            ) else {
                return false
            }

            let changed = currentIndex != index
            navigator.select(
                index
            )
            return changed
        }

        public mutating func handle(
            _ key: SurfaceInput.Key
        ) -> Event<ID>? {
            if key.isVerticalPrevious {
                return move(
                    direction: -1
                )
            }

            if key.isVerticalNext {
                return move(
                    direction: 1
                )
            }

            switch key {
            case .home:
                return selectBoundary(
                    first: true
                )

            case .end:
                return selectBoundary(
                    first: false
                )

            case .enter:
                guard let currentID else {
                    return nil
                }

                return .accepted(
                    currentID
                )

            case .escape:
                return .cancelRequested

            default:
                return nil
            }
        }

        private mutating func move(
            direction: Int
        ) -> Event<ID>? {
            guard !items.isEmpty,
                  items.contains(where: enabledProvider) else {
                return nil
            }

            let previousID = currentID

            for _ in items.indices {
                if direction < 0 {
                    navigator.moveUp()
                } else {
                    navigator.moveDown()
                }

                if currentIndex != nil {
                    break
                }
            }

            guard let currentID,
                  currentID != previousID else {
                return nil
            }

            return .currentChanged(
                currentID
            )
        }

        private mutating func selectBoundary(
            first: Bool
        ) -> Event<ID>? {
            let indices: AnySequence<Int>

            if first {
                indices = AnySequence(
                    items.indices
                )
            } else {
                indices = AnySequence(
                    items.indices.reversed()
                )
            }

            guard let index = indices.first(
                where: { index in
                    enabledProvider(
                        items[index]
                    )
                }
            ) else {
                return nil
            }

            let previousID = currentID
            navigator.select(
                index
            )

            guard let currentID,
                  currentID != previousID else {
                return nil
            }

            return .currentChanged(
                currentID
            )
        }
    }

}

extension SurfaceList.Control {
    /// Moves the current item. A single step keeps the list's wrap mode; counts,
    /// pages and positions clamp. Disabled items are skipped and not counted.
    public mutating func apply(
        _ command: SurfaceIntent.Navigation,
        pageRows: Int
    ) -> SurfaceList.Event<ID>? {
        switch command {
        case .vertical(let steps) where steps == 1 || steps == -1:
            return handle(
                steps < 0 ? .up : .down
            )

        case .first:
            return handle(
                .home
            )

        case .last:
            return handle(
                .end
            )

        case .horizontal:
            return nil

        case .position(let index):
            return moveToEnabled(
                near: index
            )

        case .vertical,
             .page,
             .halfPage:
            guard let steps = command.verticalSteps(
                pageRows: pageRows
            ) else {
                return nil
            }

            return moveClamped(
                by: steps
            )
        }
    }

    private var enabledIndices: [Int] {
        items.indices.filter { index in
            enabledProvider(items[index])
        }
    }

    private mutating func moveClamped(
        by steps: Int
    ) -> SurfaceList.Event<ID>? {
        let enabled = enabledIndices

        guard !enabled.isEmpty else {
            return nil
        }

        let current = currentIndex.flatMap { index in
            enabled.firstIndex(of: index)
        } ?? 0
        let bounded = SurfaceIntent.Navigation.bounded(
            steps,
            to: enabled.count
        )
        let target = enabled[
            min(
                enabled.count - 1,
                max(0, current + bounded)
            )
        ]

        return select(
            index: target
        )
    }

    private mutating func moveToEnabled(
        near index: Int
    ) -> SurfaceList.Event<ID>? {
        let enabled = enabledIndices

        guard !enabled.isEmpty else {
            return nil
        }

        let target = enabled.first { $0 >= index }
            ?? enabled[enabled.count - 1]

        return select(
            index: target
        )
    }

    private mutating func select(
        index: Int
    ) -> SurfaceList.Event<ID>? {
        let previousID = currentID
        let id = idProvider(items[index])

        guard select(id: id),
              id != previousID else {
            return nil
        }

        return .currentChanged(
            id
        )
    }
}
