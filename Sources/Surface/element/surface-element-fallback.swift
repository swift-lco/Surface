public extension SurfaceElement {
    /// The simpler element this one degrades to for a projection that does not
    /// draw its kind; `nil` for content and sections, which every projection
    /// draws. Each chain ends there: table → list → content, tree → list →
    /// content, tabs → sections, card → section, split → section.
    var fallback: SurfaceElement? {
        switch self {
        case .content, .section:
            return nil

        case .table(let table):
            return .list(
                .init(
                    id: table.id,
                    title: table.title,
                    items: table.rows.map { row in
                        .init(
                            id: row.id,
                            title: zip(table.columns, row.cells)
                                .map { "\($0.title): \($1)" }
                                .joined(separator: " · "),
                            tone: row.tone
                        )
                    }
                )
            )

        case .tree(let tree):
            return .list(
                .init(
                    id: tree.id,
                    title: tree.title,
                    items: Self.flatten(tree.nodes, depth: 0)
                )
            )

        case .list(let list):
            let lines = list.items.map { item in
                "- " + item.title + (item.detail.map { " — " + $0 } ?? "")
            }
            return .section(
                .init(
                    title: list.title,
                    content: [.content(.preformatted(lines.joined(separator: "\n")))]
                )
            )

        case .progress(let progress):
            return .content(.prose(progress.summary))

        case .badge(let badge):
            return .content(.prose("[" + badge.text + "]"))

        case .question(let question):
            return .section(
                .init(
                    title: question.prompt,
                    content: [.content(.preformatted(question.question.summary))]
                        + (question.detail.map { [.content(.prose($0))] } ?? [])
                )
            )

        case .actions(let actions):
            return .content(
                .prose(actions.actions.map { "[" + $0.title + "]" }.joined(separator: " "))
            )

        case .card(let card):
            var content: [SurfaceElement] = []
            if let summary = card.summary {
                content.append(.content(.prose(summary)))
            }
            content += card.body
            if let actions = card.actions {
                content.append(.actions(actions))
            }
            return .section(
                .init(
                    title: card.title,
                    content: content
                )
            )

        case .split(let split):
            return .section(
                .init(
                    content: split.children
                )
            )

        case .tabs(let tabs):
            return .section(
                .init(
                    content: tabs.tabs.map { tab in
                        .section(.init(title: tab.title, content: tab.content))
                    }
                )
            )
        }
    }

    /// The element as a projection drawing `kinds` sees it: every element of a
    /// kind outside `kinds` replaced by its fallback, all the way down.
    func resolved(
        supporting kinds: Swift.Set<Kind>
    ) -> SurfaceElement {
        let kinds = kinds.union(Kind.required)
        var element = self
        while !kinds.contains(element.kind), let simpler = element.fallback {
            element = simpler
        }
        return element.mappingChildren { $0.resolved(supporting: kinds) }
    }

    /// The element with each direct child transformed.
    func mappingChildren(
        _ transform: (SurfaceElement) -> SurfaceElement
    ) -> SurfaceElement {
        switch self {
        case .section(var section):
            section.content = section.content.map(transform)
            return .section(section)

        case .card(var card):
            card.body = card.body.map(transform)
            return .card(card)

        case .split(var split):
            split.children = split.children.map(transform)
            return .split(split)

        case .tabs(var tabs):
            for index in tabs.tabs.indices {
                tabs.tabs[index].content = tabs.tabs[index].content.map(transform)
            }
            return .tabs(tabs)

        case .content, .list, .tree, .table, .progress, .badge, .question, .actions:
            return self
        }
    }

    private static func flatten(
        _ nodes: [Tree.Node],
        depth: Int
    ) -> [List.Item] {
        nodes.flatMap { node in
            [
                List.Item(
                    id: node.id,
                    title: String(repeating: "  ", count: depth) + node.item.title,
                    detail: node.item.detail,
                    tone: node.item.tone
                ),
            ] + flatten(node.children, depth: depth + 1)
        }
    }
}

public extension SurfaceElement.Progress {
    /// `Indexing  3/10 (30%)`, or the title alone while the amount is unknown.
    var summary: String {
        guard let completed, let total else {
            return title
        }
        let percent = fraction.map { " (\(Int(($0 * 100).rounded()))%)" } ?? ""
        return "\(title)  \(completed)/\(total)\(percent)"
    }
}

public extension SurfaceQuestion {
    /// The question as plain lines: options numbered, fields listed, the
    /// expected answer named. What a line-mode fallback or a model reads.
    var summary: String {
        switch self {
        case .text(let input):
            return input.multiline ? "Answer with text (several lines allowed)." : "Answer with text."

        case .choice(let choice):
            var lines = choice.options.enumerated().map { index, option in
                "\(index + 1). \(option.label)"
                    + (option.description.map { " — " + $0 } ?? "")
                    + (option.isDestructive ? " (destructive)" : "")
            }
            if choice.rule == .one, choice.allowsCustomValue {
                lines.append("\(choice.options.count + 1). Another value (type it)")
            }
            switch choice.rule {
            case .one:
                lines.append("Choose one.")

            case .many:
                let bounds: String
                switch (choice.lowerBound, choice.upperBound) {
                case (0, nil): bounds = "any number"
                case (let low, nil): bounds = "at least \(low)"
                case (let low, let high?) where low == high: bounds = "exactly \(low)"
                case (let low, let high?): bounds = "\(low) to \(high)"
                }
                lines.append("Choose \(bounds).")
            }
            return lines.joined(separator: "\n")

        case .confirmation(let confirmation):
            return "\(confirmation.confirmLabel) or \(confirmation.cancelLabel)?"

        case .form(let form):
            return form.fields.map { field in
                "- \(field.label)" + (field.requirement == .optional ? " (optional)" : "")
            }.joined(separator: "\n")
        }
    }
}
