public extension SurfaceChoice {
    /// One row of a choice as drawn: an option, or the entry for typing a
    /// custom value.
    enum Row:
        Sendable,
        Hashable
    {
        case option(Option)
        case custom

        public enum ID:
            Sendable,
            Hashable
        {
            case option(String)
            case custom
        }

        public var id: ID {
            switch self {
            case .option(let option):
                return .option(option.id)

            case .custom:
                return .custom
            }
        }
    }

    /// Answering a choice: a cursor over the options (and the custom-value
    /// entry when allowed), the selection for `rule: many`, and the custom text.
    struct State:
        Sendable
    {
        public let choice: SurfaceChoice
        public private(set) var list: SurfaceList.Control<Row, Row.ID>
        /// Selected option identifiers; `rule: many` only.
        public private(set) var selected: Swift.Set<String>
        public private(set) var custom: SurfaceTextInput.State
        /// Whether the custom value is being typed.
        public private(set) var isEditingCustom: Bool

        public init(
            _ choice: SurfaceChoice
        ) {
            self.choice = choice
            let defaults = choice.defaults
                + choice.options.filter(\.isDefault).map(\.id)
            var rows = choice.options.map(Row.option)
            if choice.rule == .one, choice.allowsCustomValue {
                rows.append(.custom)
            }
            self.list = SurfaceList.Control(
                items: rows,
                currentID: defaults.first.map(Row.ID.option),
                id: { $0.id }
            )
            self.selected = choice.rule == .many
                ? Swift.Set(defaults)
                : []
            self.custom = SurfaceTextInput.State()
            self.isEditingCustom = false
        }

        public var context: SurfaceContext {
            isEditingCustom ? .text : .items
        }

        public var currentOption: Option? {
            guard case .option(let option)? = list.currentItem else {
                return nil
            }
            return option
        }

        /// The current option's preview, shown beside or below the options.
        public var preview: SurfaceContent? {
            currentOption?.preview
        }

        /// Selected identifiers in option order.
        public var orderedSelection: [String] {
            choice.options.map(\.id).filter(selected.contains)
        }

        public mutating func apply(
            _ intent: SurfaceIntent,
            pageRows: Int
        ) -> SurfaceQuestion.Step? {
            if isEditingCustom {
                return applyWhileEditing(intent)
            }

            switch intent {
            case .navigate(let navigation):
                return list.apply(navigation, pageRows: pageRows) == nil ? nil : .changed

            case .pick(let identifier):
                return list.select(id: .option(identifier.rawValue)) ? .changed : nil

            case .toggle:
                guard choice.rule == .many, let option = currentOption else {
                    return nil
                }
                if selected.contains(option.id) {
                    selected.remove(option.id)
                    return .changed
                }
                if let maximum = choice.upperBound, selected.count >= maximum {
                    return .refuse(.tooManySelections(maximum))
                }
                selected.insert(option.id)
                return .changed

            case .activate,
                 .submit:
                switch choice.rule {
                case .many:
                    return .propose(
                        .choice(.init(selected: orderedSelection))
                    )

                case .one:
                    switch list.currentItem {
                    case .option(let option)?:
                        return .propose(
                            .choice(.option(option.id))
                        )

                    case .custom?:
                        isEditingCustom = true
                        return .changed

                    case nil:
                        return nil
                    }
                }

            case .edit(let edit):
                // Typing on the custom entry starts the custom value.
                guard case .custom? = list.currentItem else {
                    return nil
                }
                isEditingCustom = true
                custom.apply(edit)
                return .changed

            case .cancel:
                return .cancel

            case .focus,
                 .expand,
                 .collapse,
                 .find,
                 .skip,
                 .answer:
                return nil
            }
        }

        /// Starts typing a custom value, as dictation into the answer does.
        public mutating func beginCustomValue() -> Bool {
            guard choice.rule == .one, choice.allowsCustomValue else {
                return false
            }
            _ = list.select(id: .custom)
            isEditingCustom = true
            return true
        }

        private mutating func applyWhileEditing(
            _ intent: SurfaceIntent
        ) -> SurfaceQuestion.Step? {
            switch intent {
            case .edit(let edit):
                return custom.apply(edit) ? .changed : nil

            case .activate,
                 .submit:
                return .propose(
                    .choice(.custom(custom.text))
                )

            case .cancel:
                isEditingCustom = false
                return .changed

            default:
                return nil
            }
        }
    }
}
