/// What an interface shows, as values: content to read, questions to answer,
/// lists, trees and tables to browse, actions to take, and how they are
/// grouped. No sizes, colours or fonts; a projection (terminal, SwiftUI, text)
/// decides how each element is drawn, and falls back to a simpler element for
/// kinds it does not draw (see `fallback`).
public indirect enum SurfaceElement:
    Sendable,
    Codable,
    Hashable
{
    // Display.
    case content(SurfaceContent)
    case list(List)
    case tree(Tree)
    case table(Table)
    case progress(Progress)
    case badge(Badge)

    // Interaction.
    case question(Question)
    case actions(Actions)

    // Composition.
    case section(Section)
    case card(Card)
    case split(Split)
    case tabs(Tabs)

    public enum Kind:
        String,
        Sendable,
        Codable,
        Hashable,
        CaseIterable
    {
        case content
        case list
        case tree
        case table
        case progress
        case badge
        case question
        case actions
        case section
        case card
        case split
        case tabs

        /// Drawn by every projection; every fallback chain ends in these.
        public static let required: Swift.Set<Kind> = [.content, .section]
    }

    public var kind: Kind {
        switch self {
        case .content: .content
        case .list: .list
        case .tree: .tree
        case .table: .table
        case .progress: .progress
        case .badge: .badge
        case .question: .question
        case .actions: .actions
        case .section: .section
        case .card: .card
        case .split: .split
        case .tabs: .tabs
        }
    }

    /// The identifier of an element that keeps state (a cursor, an answer, a
    /// selected tab) and can take focus; `nil` for display-only elements.
    public var identifier: SurfaceIdentifier? {
        switch self {
        case .list(let list): list.id
        case .tree(let tree): tree.id
        case .table(let table): table.id
        case .question(let question): question.id
        case .actions(let actions): actions.id
        case .tabs(let tabs): tabs.id
        case .content, .progress, .badge, .section, .card, .split: nil
        }
    }

    /// The elements directly inside this one.
    public var children: [SurfaceElement] {
        switch self {
        case .section(let section):
            return section.content

        case .card(let card):
            return card.body + (card.actions.map { [.actions($0)] } ?? [])

        case .split(let split):
            return split.children

        case .tabs(let tabs):
            return tabs.tabs.flatMap(\.content)

        case .content, .list, .tree, .table, .progress, .badge, .question, .actions:
            return []
        }
    }

    /// This element and everything inside it, depth first, in reading order.
    public var flattened: [SurfaceElement] {
        [self] + children.flatMap(\.flattened)
    }
}

public extension SurfaceElement {
    struct List:
        Sendable,
        Codable,
        Hashable
    {
        public struct Item:
            Sendable,
            Codable,
            Hashable,
            Identifiable
        {
            public var id: SurfaceIdentifier
            public var title: String
            public var detail: String?
            public var tone: SurfaceTone
            public var isEnabled: Bool

            public init(
                id: SurfaceIdentifier,
                title: String,
                detail: String? = nil,
                tone: SurfaceTone = .neutral,
                isEnabled: Bool = true
            ) {
                self.id = id
                self.title = title
                self.detail = detail
                self.tone = tone
                self.isEnabled = isEnabled
            }
        }

        public var id: SurfaceIdentifier
        public var title: String?
        public var items: [Item]

        public init(
            id: SurfaceIdentifier,
            title: String? = nil,
            items: [Item]
        ) {
            self.id = id
            self.title = title
            self.items = items
        }
    }

    struct Tree:
        Sendable,
        Codable,
        Hashable
    {
        public struct Item:
            Sendable,
            Codable,
            Hashable
        {
            public var title: String
            public var detail: String?
            public var tone: SurfaceTone

            public init(
                title: String,
                detail: String? = nil,
                tone: SurfaceTone = .neutral
            ) {
                self.title = title
                self.detail = detail
                self.tone = tone
            }
        }

        public struct Node:
            Sendable,
            Codable,
            Hashable,
            Identifiable
        {
            public var id: SurfaceIdentifier
            public var item: Item
            public var children: [Node]

            public init(
                id: SurfaceIdentifier,
                title: String,
                detail: String? = nil,
                tone: SurfaceTone = .neutral,
                children: [Node] = []
            ) {
                self.id = id
                self.item = Item(title: title, detail: detail, tone: tone)
                self.children = children
            }

            /// The node as the tree state browses it.
            public var stateNode: SurfaceTree.Node<Item> {
                SurfaceTree.Node(
                    id: id,
                    item: item,
                    searchText: [item.title, item.detail].compactMap { $0 }.joined(separator: " "),
                    children: children.map(\.stateNode)
                )
            }
        }

        public var id: SurfaceIdentifier
        public var title: String?
        public var nodes: [Node]

        public init(
            id: SurfaceIdentifier,
            title: String? = nil,
            nodes: [Node]
        ) {
            self.id = id
            self.title = title
            self.nodes = nodes
        }
    }

    struct Table:
        Sendable,
        Codable,
        Hashable
    {
        public struct Column:
            Sendable,
            Codable,
            Hashable,
            Identifiable
        {
            public enum Alignment:
                String,
                Sendable,
                Codable,
                Hashable
            {
                case leading
                case trailing
            }

            public var id: SurfaceIdentifier
            public var title: String
            public var alignment: Alignment

            public init(
                id: SurfaceIdentifier,
                title: String,
                alignment: Alignment = .leading
            ) {
                self.id = id
                self.title = title
                self.alignment = alignment
            }
        }

        public struct Row:
            Sendable,
            Codable,
            Hashable,
            Identifiable
        {
            public var id: SurfaceIdentifier
            /// One cell per column, in column order.
            public var cells: [String]
            public var tone: SurfaceTone

            public init(
                id: SurfaceIdentifier,
                cells: [String],
                tone: SurfaceTone = .neutral
            ) {
                self.id = id
                self.cells = cells
                self.tone = tone
            }
        }

        public var id: SurfaceIdentifier
        public var title: String?
        public var columns: [Column]
        public var rows: [Row]

        public init(
            id: SurfaceIdentifier,
            title: String? = nil,
            columns: [Column],
            rows: [Row]
        ) {
            self.id = id
            self.title = title
            self.columns = columns
            self.rows = rows
        }
    }

    struct Progress:
        Sendable,
        Codable,
        Hashable
    {
        public var title: String
        /// Units done and in all; both `nil` while the amount is unknown.
        public var completed: Int?
        public var total: Int?
        public var tone: SurfaceTone

        public init(
            title: String,
            completed: Int? = nil,
            total: Int? = nil,
            tone: SurfaceTone = .active
        ) {
            self.title = title
            self.completed = completed
            self.total = total
            self.tone = tone
        }

        /// Between 0 and 1 when both amounts are known.
        public var fraction: Double? {
            guard let completed, let total, total > 0 else {
                return nil
            }
            return min(1, max(0, Double(completed) / Double(total)))
        }
    }

    struct Badge:
        Sendable,
        Codable,
        Hashable
    {
        public var text: String
        public var tone: SurfaceTone

        public init(
            _ text: String,
            tone: SurfaceTone = .neutral
        ) {
            self.text = text
            self.tone = tone
        }
    }

    /// A question as an element: what is asked, why, and the question itself.
    struct Question:
        Sendable,
        Codable,
        Hashable
    {
        public var id: SurfaceIdentifier
        public var prompt: String
        public var detail: String?
        public var requirement: SurfaceQuestion.Requirement
        public var question: SurfaceQuestion

        public init(
            id: SurfaceIdentifier,
            prompt: String,
            detail: String? = nil,
            requirement: SurfaceQuestion.Requirement = .required,
            question: SurfaceQuestion
        ) {
            self.id = id
            self.prompt = prompt
            self.detail = detail
            self.requirement = requirement
            self.question = question
        }
    }

    struct Action:
        Sendable,
        Codable,
        Hashable,
        Identifiable
    {
        public var id: SurfaceIdentifier
        public var title: String
        /// What the action does, shown while it is current (or as help).
        public var detail: String?
        public var role: SurfaceRole
        public var isEnabled: Bool

        public init(
            id: SurfaceIdentifier,
            title: String,
            detail: String? = nil,
            role: SurfaceRole = .secondary,
            isEnabled: Bool = true
        ) {
            self.id = id
            self.title = title
            self.detail = detail
            self.role = role
            self.isEnabled = isEnabled
        }
    }

    /// Titled actions; the first enabled primary one is current initially, and
    /// a destructive one never is.
    struct Actions:
        Sendable,
        Codable,
        Hashable
    {
        public var id: SurfaceIdentifier
        public var actions: [Action]

        public init(
            id: SurfaceIdentifier,
            actions: [Action]
        ) {
            self.id = id
            self.actions = actions
        }

        public var initial: SurfaceIdentifier? {
            let enabled = actions.filter(\.isEnabled)
            return (enabled.first { $0.role == .primary }
                ?? enabled.first { $0.role != .destructive })?.id
        }
    }

    struct Section:
        Sendable,
        Codable,
        Hashable
    {
        public var title: String?
        public var content: [SurfaceElement]

        public init(
            title: String? = nil,
            content: [SurfaceElement]
        ) {
            self.title = title
            self.content = content
        }
    }

    struct Card:
        Sendable,
        Codable,
        Hashable
    {
        public var title: String
        public var summary: String?
        public var tone: SurfaceTone
        public var body: [SurfaceElement]
        public var actions: Actions?

        public init(
            title: String,
            summary: String? = nil,
            tone: SurfaceTone = .neutral,
            body: [SurfaceElement] = [],
            actions: Actions? = nil
        ) {
            self.title = title
            self.summary = summary
            self.tone = tone
            self.body = body
            self.actions = actions
        }
    }

    /// Children side by side (`horizontal`) or stacked (`vertical`): the
    /// layout-tree idea, without sizes.
    struct Split:
        Sendable,
        Codable,
        Hashable
    {
        public enum Axis:
            String,
            Sendable,
            Codable,
            Hashable
        {
            case horizontal
            case vertical
        }

        public var axis: Axis
        public var children: [SurfaceElement]

        public init(
            axis: Axis,
            children: [SurfaceElement]
        ) {
            self.axis = axis
            self.children = children
        }
    }

    struct Tabs:
        Sendable,
        Codable,
        Hashable
    {
        public struct Tab:
            Sendable,
            Codable,
            Hashable,
            Identifiable
        {
            public var id: SurfaceIdentifier
            public var title: String
            public var content: [SurfaceElement]

            public init(
                id: SurfaceIdentifier,
                title: String,
                content: [SurfaceElement]
            ) {
                self.id = id
                self.title = title
                self.content = content
            }
        }

        public var id: SurfaceIdentifier
        public var tabs: [Tab]

        public init(
            id: SurfaceIdentifier,
            tabs: [Tab]
        ) {
            self.id = id
            self.tabs = tabs
        }
    }
}
