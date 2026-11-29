/// The interaction engine for one surface: the element tree, the state of each
/// element that keeps any (answers, cursors, expanded nodes, the selected tab),
/// and focus between them. Front ends feed it intents (from any interpreter
/// and device) and draw it; it never draws and never reads raw input.
public struct SurfaceSession:
    Sendable
{
    /// What an intent did, and to which element.
    public struct Event:
        Sendable,
        Hashable
    {
        public var element: SurfaceIdentifier
        public var event: SurfaceEvent

        public init(
            element: SurfaceIdentifier,
            event: SurfaceEvent
        ) {
            self.element = element
            self.event = event
        }
    }

    public typealias ListControl = SurfaceList.Control<SurfaceElement.List.Item, SurfaceIdentifier>
    public typealias TableControl = SurfaceList.Control<SurfaceElement.Table.Row, SurfaceIdentifier>
    public typealias ActionControl = SurfaceList.Control<SurfaceElement.Action, SurfaceIdentifier>
    public typealias TreeState = SurfaceTree.State<SurfaceElement.Tree.Item>

    public private(set) var root: SurfaceElement
    public private(set) var focus: SurfaceFocus.Ring<SurfaceIdentifier>

    public private(set) var questions: [SurfaceIdentifier: SurfaceQuestion.State] = [:]
    public private(set) var lists: [SurfaceIdentifier: ListControl] = [:]
    public private(set) var tables: [SurfaceIdentifier: TableControl] = [:]
    public private(set) var actions: [SurfaceIdentifier: ActionControl] = [:]
    public private(set) var trees: [SurfaceIdentifier: TreeState] = [:]
    /// The selected tab of each tab group.
    public private(set) var selectedTabs: [SurfaceIdentifier: SurfaceIdentifier] = [:]

    public init(
        _ root: SurfaceElement
    ) throws {
        self.root = root
        self.focus = SurfaceFocus.Ring(order: [])
        try update(root)
    }

    /// A session over elements without trees (a question, a dialog of
    /// actions), which cannot fail: only a tree's duplicate identifiers can.
    public init(
        question root: SurfaceElement
    ) {
        precondition(
            !root.flattened.contains { $0.kind == .tree },
            "SurfaceSession(question:) takes no trees; use init(_:)"
        )
        self.root = root
        self.focus = SurfaceFocus.Ring(order: [])
        // No tree, so updating cannot throw.
        try? update(root)
    }

    /// Replaces the elements. An element that keeps its identifier and kind
    /// keeps its state: a list or tree keeps its cursor on the same item, a
    /// question its answer so far unless the question itself changed.
    public mutating func update(
        _ root: SurfaceElement
    ) throws {
        let previous = self
        self.root = root
        questions = [:]
        lists = [:]
        tables = [:]
        actions = [:]
        trees = [:]
        var tabs: [SurfaceIdentifier: SurfaceIdentifier] = [:]

        for element in root.flattened {
            switch element {
            case .question(let question):
                if let kept = previous.questions[question.id],
                   kept.question == question.question,
                   kept.requirement == question.requirement
                {
                    questions[question.id] = kept
                } else {
                    questions[question.id] = SurfaceQuestion.State(
                        question.question,
                        requirement: question.requirement
                    )
                }

            case .list(let list):
                var control = previous.lists[list.id] ?? ListControl(
                    items: list.items,
                    id: { $0.id },
                    isEnabled: { $0.isEnabled }
                )
                control.updateItems(list.items)
                lists[list.id] = control

            case .table(let table):
                var control = previous.tables[table.id] ?? TableControl(
                    items: table.rows,
                    id: { $0.id }
                )
                control.updateItems(table.rows)
                tables[table.id] = control

            case .actions(let group):
                var control = previous.actions[group.id] ?? ActionControl(
                    items: group.actions,
                    currentID: group.initial,
                    wrapMode: .clamp,
                    id: { $0.id },
                    isEnabled: { $0.isEnabled }
                )
                control.updateItems(group.actions)
                actions[group.id] = control

            case .tree(let tree):
                let nodes = tree.nodes.map(\.stateNode)
                if var kept = previous.trees[tree.id] {
                    try kept.update(roots: nodes)
                    trees[tree.id] = kept
                } else {
                    trees[tree.id] = try TreeState(roots: nodes)
                }

            case .tabs(let group):
                let kept = previous.selectedTabs[group.id]
                tabs[group.id] = group.tabs.contains { $0.id == kept }
                    ? kept
                    : group.tabs.first?.id

            case .content, .progress, .badge, .section, .card, .split:
                break
            }
        }
        selectedTabs = tabs
        focus.updateOrder(focusOrder())
    }

    public var focused: SurfaceIdentifier? {
        focus.focused
    }

    /// How input should be read for the focused element.
    public var context: SurfaceContext {
        guard let focused else {
            return .document
        }
        if let question = questions[focused] {
            return question.context
        }
        if let tree = trees[focused] {
            return tree.context
        }
        return .items
    }

    public mutating func apply(
        _ intent: SurfaceIntent,
        pageRows: Int = 10
    ) -> Event? {
        switch intent {
        case .focus(let direction) where !focusedElementTakesFocus:
            let moved: Bool
            switch direction {
            case .next, .into:
                moved = focus.moveNext()
            case .previous, .out:
                moved = focus.movePrevious()
            }
            guard moved, let focused else { return nil }
            return Event(element: focused, event: .changed)

        case .pick(let identifier):
            if focus.order.contains(identifier) {
                guard focus.focus(identifier) else { return nil }
                return Event(element: identifier, event: .changed)
            }
            if let owner = owner(of: identifier), owner != focused {
                focus.focus(owner)
            }

        default:
            break
        }

        guard let focused,
              let event = route(intent, to: focused, pageRows: pageRows)
        else {
            return nil
        }
        return Event(element: focused, event: event)
    }

    /// A form moves between its own fields on Tab; everything else lets Tab
    /// move between elements.
    private var focusedElementTakesFocus: Bool {
        guard let focused, case .form? = questions[focused].map(\.kind) else {
            return false
        }
        return true
    }

    private mutating func route(
        _ intent: SurfaceIntent,
        to element: SurfaceIdentifier,
        pageRows: Int
    ) -> SurfaceEvent? {
        if var question = questions[element] {
            defer { questions[element] = question }
            return question.apply(intent, pageRows: pageRows)
        }
        if var tree = trees[element] {
            defer { trees[element] = tree }
            return tree.apply(intent, pageRows: pageRows)
        }
        if var control = lists[element] {
            defer { lists[element] = control }
            return Self.browse(&control, intent, pageRows: pageRows)
        }
        if var control = tables[element] {
            defer { tables[element] = control }
            return Self.browse(&control, intent, pageRows: pageRows)
        }
        if var control = actions[element] {
            defer { actions[element] = control }
            return Self.press(&control, intent, in: element, root: root)
        }
        if let selected = selectedTabs[element] {
            return selectTab(in: element, from: selected, intent)
        }
        return nil
    }

    private static func browse<Item>(
        _ control: inout SurfaceList.Control<Item, SurfaceIdentifier>,
        _ intent: SurfaceIntent,
        pageRows: Int
    ) -> SurfaceEvent? {
        switch intent {
        case .navigate(let navigation):
            return control.apply(navigation, pageRows: pageRows) == nil ? nil : .changed

        case .pick(let identifier):
            return control.select(id: identifier) ? .changed : nil

        case .activate:
            return control.currentID.map(SurfaceEvent.activated)

        case .toggle:
            return control.currentID.map(SurfaceEvent.toggled)

        case .cancel:
            return .dismissed

        default:
            return nil
        }
    }

    /// Buttons: either axis moves, a press or a pick activates, and a
    /// dismissal presses the cancel action when there is one.
    private static func press(
        _ control: inout ActionControl,
        _ intent: SurfaceIntent,
        in element: SurfaceIdentifier,
        root: SurfaceElement
    ) -> SurfaceEvent? {
        switch intent {
        case .navigate(.horizontal(let steps)):
            return control.apply(.vertical(steps), pageRows: 1) == nil ? nil : .changed

        case .navigate(let navigation):
            return control.apply(navigation, pageRows: 1) == nil ? nil : .changed

        case .pick(let identifier):
            guard control.items.contains(where: { $0.id == identifier && $0.isEnabled }) else {
                return nil
            }
            _ = control.select(id: identifier)
            return .activated(identifier)

        case .activate,
             .submit:
            return control.currentID.map(SurfaceEvent.activated)

        case .cancel:
            if let cancel = control.items.first(where: { $0.role == .cancel && $0.isEnabled }) {
                return .activated(cancel.id)
            }
            return .dismissed

        default:
            return nil
        }
    }

    private mutating func selectTab(
        in group: SurfaceIdentifier,
        from selected: SurfaceIdentifier,
        _ intent: SurfaceIntent
    ) -> SurfaceEvent? {
        guard case .tabs(let tabs)? = root.flattened.first(where: { $0.identifier == group }),
              let index = tabs.tabs.firstIndex(where: { $0.id == selected })
        else {
            return nil
        }
        let target: Int
        switch intent {
        case .navigate(.horizontal(let steps)),
             .navigate(.vertical(let steps)):
            target = min(max(0, index + steps), tabs.tabs.count - 1)
        case .navigate(.first):
            target = 0
        case .navigate(.last):
            target = tabs.tabs.count - 1
        case .pick(let identifier):
            guard let picked = tabs.tabs.firstIndex(where: { $0.id == identifier }) else { return nil }
            target = picked
        default:
            return nil
        }
        guard target != index else { return nil }
        selectedTabs[group] = tabs.tabs[target].id
        focus.updateOrder(focusOrder())
        return .changed
    }

    /// Elements that take focus, in reading order, skipping the content of
    /// tabs that are not selected.
    private func focusOrder() -> [SurfaceIdentifier] {
        var order: [SurfaceIdentifier] = []
        visit(root, into: &order)
        return order
    }

    private func visit(
        _ element: SurfaceElement,
        into order: inout [SurfaceIdentifier]
    ) {
        if let identifier = element.identifier {
            order.append(identifier)
        }
        if case .tabs(let tabs) = element {
            let selected = selectedTabs[tabs.id]
            for tab in tabs.tabs where tab.id == selected {
                for child in tab.content {
                    visit(child, into: &order)
                }
            }
            return
        }
        for child in element.children {
            visit(child, into: &order)
        }
    }

    /// The focusable element that holds an item: a list entry, tree node,
    /// table row, action, choice option, form field or tab.
    private func owner(
        of item: SurfaceIdentifier
    ) -> SurfaceIdentifier? {
        for element in root.flattened {
            switch element {
            case .list(let list) where list.items.contains(where: { $0.id == item }):
                return list.id
            case .table(let table) where table.rows.contains(where: { $0.id == item }):
                return table.id
            case .actions(let group) where group.actions.contains(where: { $0.id == item }):
                return group.id
            case .tabs(let tabs) where tabs.tabs.contains(where: { $0.id == item }):
                return tabs.id
            case .tree(let tree) where Self.contains(item, in: tree.nodes):
                return tree.id
            case .question(let question) where question.question.contains(item):
                return question.id
            default:
                continue
            }
        }
        return nil
    }

    private static func contains(
        _ item: SurfaceIdentifier,
        in nodes: [SurfaceElement.Tree.Node]
    ) -> Bool {
        nodes.contains { $0.id == item || contains(item, in: $0.children) }
    }
}

private extension SurfaceQuestion {
    func contains(
        _ item: SurfaceIdentifier
    ) -> Bool {
        switch self {
        case .choice(let choice):
            return choice.options.contains { $0.id == item.rawValue }
        case .form(let form):
            return form.fields.contains { $0.id == item.rawValue }
        case .confirmation:
            return SurfaceConfirmation.Action(rawValue: item.rawValue) != nil
        case .text:
            return false
        }
    }
}
