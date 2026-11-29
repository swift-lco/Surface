import Surface

/// Elements as plain text: what a pipe, a log, a line-mode terminal or a model
/// reads. Draws every kind; with a session it marks the cursor (`›`), the
/// selection, the current option's preview and why an answer was refused.
public struct SurfaceTextProjection:
    SurfaceProjection
{
    /// Columns prose wraps to.
    public var width: Int

    public init(
        width: Int = 80
    ) {
        self.width = max(20, width)
    }

    public var supportedKinds: Set<SurfaceElement.Kind> {
        Set(SurfaceElement.Kind.allCases)
    }

    public func draw(
        _ element: SurfaceElement,
        session: SurfaceSession?
    ) -> String {
        lines(element, session: session, depth: 0).joined(separator: "\n")
    }

    func lines(
        _ element: SurfaceElement,
        session: SurfaceSession?,
        depth: Int
    ) -> [String] {
        switch element {
        case .content(let content):
            return lines(content)

        case .list(let list):
            let control = session?.lists[list.id]
            return heading(list.title, depth: depth) + list.items.map { item in
                cursor(control?.currentID == item.id)
                    + marker(item.tone)
                    + item.title
                    + (item.detail.map { " — " + $0 } ?? "")
                    + (item.isEnabled ? "" : " (unavailable)")
            }

        case .tree(let tree):
            return heading(tree.title, depth: depth) + treeLines(tree, session: session)

        case .table(let table):
            return heading(table.title, depth: depth)
                + tableLines(table, current: session?.tables[table.id]?.currentID)

        case .progress(let progress):
            guard let fraction = progress.fraction else {
                return [marker(progress.tone) + progress.summary]
            }
            let filled = Int((fraction * 20).rounded())
            let bar = "[" + String(repeating: "#", count: filled) + String(repeating: "-", count: 20 - filled) + "]"
            return [marker(progress.tone) + progress.summary + "  " + bar]

        case .badge(let badge):
            return [marker(badge.tone) + "[" + badge.text + "]"]

        case .question(let question):
            return questionLines(question, state: session?.questions[question.id], depth: depth)

        case .actions(let group):
            let current = session?.actions[group.id]?.currentID ?? group.initial
            let titles = group.actions.map { action in
                let title = action.title + (action.role == .destructive ? " (destructive)" : "")
                guard action.isEnabled else { return "(" + title + ")" }
                return action.id == current && session != nil ? "[" + title + "]" : " " + title + " "
            }
            return [titles.joined(separator: " ")]

        case .section(let section):
            return heading(section.title, depth: depth) + blocks(section.content, session: session, depth: depth + 1)

        case .card(let card):
            var body: [SurfaceElement] = card.summary.map { [.content(.prose($0))] } ?? []
            body += card.body
            if let actions = card.actions {
                body.append(.actions(actions))
            }
            return heading(marker(card.tone) + card.title, depth: depth) + blocks(body, session: session, depth: depth + 1)

        case .split(let split):
            return blocks(split.children, session: session, depth: depth)

        case .tabs(let tabs):
            let selected = session?.selectedTabs[tabs.id] ?? tabs.tabs.first?.id
            let header = tabs.tabs.map { $0.id == selected ? "[" + $0.title + "]" : " " + $0.title + " " }
                .joined(separator: " ")
            let content = tabs.tabs.first { $0.id == selected }?.content ?? []
            return [header, ""] + blocks(content, session: session, depth: depth + 1)
        }
    }

    // MARK: Content

    func lines(
        _ content: SurfaceContent
    ) -> [String] {
        switch content.format {
        case .prose:
            return content.lines.flatMap { wrap(String($0)) }

        case .preformatted, .diff:
            return content.lines.map(String.init)

        case .code:
            return ["```" + (content.language ?? "")] + content.lines.map(String.init) + ["```"]
        }
    }

    // MARK: Questions

    private func questionLines(
        _ element: SurfaceElement.Question,
        state: SurfaceQuestion.State?,
        depth: Int
    ) -> [String] {
        var lines = heading(element.prompt, depth: depth)
        if let detail = element.detail {
            lines += wrap(detail)
        }

        switch (element.question, state?.kind) {
        case (.choice(let choice), .choice(let choiceState)?):
            lines += choiceLines(choice, state: choiceState)

        case (.confirmation(let confirmation), .confirmation(let confirmationState)?):
            let confirm = confirmation.confirmLabel + (confirmation.isDestructive ? " (destructive)" : "")
            lines.append(
                confirmationState.confirms
                    ? "[" + confirm + "]  " + confirmation.cancelLabel
                    : " " + confirm + "  [" + confirmation.cancelLabel + "]"
            )

        case (.form(let form), .form(let formState)?):
            for field in form.fields {
                let included = formState.included.contains(field.id)
                let value = included ? formState.text(of: field.id) : "(omitted)"
                lines.append(cursor(formState.focusedField?.id == field.id) + field.label + ": " + value)
            }

        case (.text, .text(let answering)?):
            lines.append("> " + answering.state.text)

        default:
            lines += element.question.summary.split(separator: "\n").map(String.init)
        }

        if let refusal = state?.refusal {
            lines.append("! " + (refusal.errorDescription ?? "\(refusal)"))
        }
        return lines
    }

    private func choiceLines(
        _ choice: SurfaceChoice,
        state: SurfaceChoice.State
    ) -> [String] {
        var lines: [String] = []
        for (index, option) in choice.options.enumerated() {
            let isCurrent = state.list.currentID == .option(option.id)
            let mark: String
            switch choice.rule {
            case .one: mark = "\(index + 1). "
            case .many: mark = state.selected.contains(option.id) ? "[x] " : "[ ] "
            }
            lines.append(
                cursor(isCurrent)
                    + mark
                    + option.label
                    + (option.description.map { " — " + $0 } ?? "")
                    + (option.isDestructive ? " (destructive)" : "")
            )
            if isCurrent, let preview = option.preview {
                lines += self.lines(preview).map { "      " + $0 }
            }
        }
        if choice.rule == .one, choice.allowsCustomValue {
            let isCurrent = state.list.currentID == .custom
            let typed = state.isEditingCustom ? ": " + state.custom.text + "▏" : ""
            lines.append(cursor(isCurrent) + "\(choice.options.count + 1). Another value" + typed)
        }
        return lines
    }

    // MARK: Trees and tables

    private func treeLines(
        _ tree: SurfaceElement.Tree,
        session: SurfaceSession?
    ) -> [String] {
        guard let state = session?.trees[tree.id] else {
            return flatTree(tree.nodes, depth: 0)
        }
        var lines: [String] = []
        if state.isFiltering || state.isEditingQuery {
            lines.append("filter: " + state.query.text + (state.isEditingQuery ? "▏" : "") + "  (\(state.matchCount) matches)")
        }
        for row in state.rows {
            let disclosure = row.isBranch ? (row.isExpanded ? "▾ " : "▸ ") : "  "
            lines.append(
                cursor(row.isCurrent)
                    + String(repeating: "  ", count: row.depth)
                    + disclosure
                    + marker(row.node.item.tone)
                    + row.node.item.title
                    + (row.node.item.detail.map { " — " + $0 } ?? "")
            )
        }
        return lines
    }

    private func flatTree(
        _ nodes: [SurfaceElement.Tree.Node],
        depth: Int
    ) -> [String] {
        nodes.flatMap { node in
            ["  " + String(repeating: "  ", count: depth) + (node.children.isEmpty ? "  " : "▾ ") + node.item.title]
                + flatTree(node.children, depth: depth + 1)
        }
    }

    private func tableLines(
        _ table: SurfaceElement.Table,
        current: SurfaceIdentifier?
    ) -> [String] {
        let widths = table.columns.indices.map { column in
            ([table.columns[column].title] + table.rows.map { column < $0.cells.count ? $0.cells[column] : "" })
                .map(\.count)
                .max() ?? 0
        }
        func line(_ cells: [String]) -> String {
            table.columns.indices.map { column in
                let cell = column < cells.count ? cells[column] : ""
                let padding = String(repeating: " ", count: widths[column] - cell.count)
                return table.columns[column].alignment == .trailing ? padding + cell : cell + padding
            }.joined(separator: "  ")
        }
        var lines = ["  " + line(table.columns.map(\.title))]
        lines.append("  " + widths.map { String(repeating: "-", count: $0) }.joined(separator: "  "))
        for row in table.rows {
            lines.append(cursor(row.id == current) + line(row.cells))
        }
        return lines
    }

    // MARK: Shared

    private func blocks(
        _ elements: [SurfaceElement],
        session: SurfaceSession?,
        depth: Int
    ) -> [String] {
        var result: [String] = []
        for element in elements {
            let block = lines(element, session: session, depth: depth)
            guard !block.isEmpty else { continue }
            if !result.isEmpty {
                result.append("")
            }
            result += block
        }
        return result
    }

    private func heading(
        _ title: String?,
        depth: Int
    ) -> [String] {
        guard let title, !title.isEmpty else {
            return []
        }
        return [String(repeating: "#", count: min(depth + 1, 6)) + " " + title]
    }

    private func cursor(
        _ isCurrent: Bool
    ) -> String {
        isCurrent ? "› " : "  "
    }

    private func marker(
        _ tone: SurfaceTone
    ) -> String {
        switch tone {
        case .neutral: ""
        case .active: "• "
        case .success: "✓ "
        case .warning: "! "
        case .failure: "✗ "
        }
    }

    /// Greedy word wrap at `width`; a word longer than the width gets its own line.
    func wrap(
        _ text: String
    ) -> [String] {
        guard !text.isEmpty else {
            return [""]
        }
        var lines: [String] = []
        var line = ""
        for word in text.split(separator: " ", omittingEmptySubsequences: false) {
            if line.isEmpty {
                line = String(word)
            } else if line.count + 1 + word.count <= width {
                line += " " + word
            } else {
                lines.append(line)
                line = String(word)
            }
        }
        lines.append(line)
        return lines
    }
}
