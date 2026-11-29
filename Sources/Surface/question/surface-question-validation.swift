import Foundation

public extension SurfaceQuestion {
    /// Throws when the question itself is malformed: empty or duplicate options or
    /// fields, bounds that cannot be met, defaults that are not declared.
    func validate() throws {
        switch self {
        case .text(let spec):
            try Self.requireTextConstraint(
                spec.constraint
            )

            if let defaultText = spec.defaultText {
                _ = try Self.text(
                    defaultText,
                    constraint: spec.constraint
                )
            }

        case .choice(let spec):
            try Self.requireChoice(
                spec
            )

        case .confirmation(let spec):
            guard !Self.isBlank(spec.confirmLabel),
                  !Self.isBlank(spec.cancelLabel)
            else {
                throw Error.emptyConfirmationLabel
            }

        case .form(let spec):
            guard !spec.fields.isEmpty else {
                throw Error.emptyForm
            }

            var fieldIDs: Set<String> = []

            for field in spec.fields {
                try Self.requireCanonicalIdentifier(
                    field.id,
                    invalid: Error.invalidFieldID
                )

                guard fieldIDs.insert(field.id).inserted else {
                    throw Error.duplicateFieldID(
                        field.id
                    )
                }

                guard !Self.isBlank(field.label) else {
                    throw Error.emptyFieldLabel(
                        field.id
                    )
                }

                try Self.requireTextConstraint(
                    field.constraint
                )

                if let defaultText = field.defaultText {
                    _ = try Self.text(
                        defaultText,
                        constraint: field.constraint
                    )
                }
            }
        }
    }

    /// The answer normalized for this question (trimmed text, de-duplicated option
    /// identifiers in option order, form defaults filled in), or an error when it
    /// does not answer it.
    func refine(
        _ answer: SurfaceAnswer
    ) throws -> SurfaceAnswer {
        switch (self, answer) {
        case (.text(let spec), .text(let value)):
            return .text(
                try Self.text(
                    value,
                    constraint: spec.constraint
                )
            )

        case (.choice(let spec), .choice(let value)):
            return .choice(
                try Self.choice(
                    value,
                    spec: spec
                )
            )

        case (.confirmation, .confirmation(let value)):
            return .confirmation(
                value
            )

        case (.form(let spec), .form(let value)):
            return .form(
                try Self.form(
                    value,
                    spec: spec
                )
            )

        default:
            throw Error.answerKindMismatch
        }
    }
}

private extension SurfaceQuestion {
    static func isBlank(
        _ value: String
    ) -> Bool {
        value.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty
    }

    static func requireChoice(
        _ spec: SurfaceChoice
    ) throws {
        guard !spec.options.isEmpty else {
            throw Error.emptyChoices
        }

        var optionIDs: Set<String> = []

        for option in spec.options {
            try requireCanonicalIdentifier(
                option.id,
                invalid: Error.invalidChoiceID
            )

            guard optionIDs.insert(option.id).inserted else {
                throw Error.duplicateChoiceID(
                    option.id
                )
            }

            guard !isBlank(option.label) else {
                throw Error.emptyChoiceLabel(
                    option.id
                )
            }
        }

        switch spec.rule {
        case .one:
            guard spec.minimum == nil, spec.maximum == nil else {
                throw Error.invalidSelectionBounds(
                    minimum: spec.minimum ?? 1,
                    maximum: spec.maximum
                )
            }

        case .many:
            guard !spec.allowsCustomValue else {
                throw Error.customValueNotAllowed
            }

            try requireSelectionBounds(
                spec
            )
        }

        var defaults: Set<String> = []

        for id in spec.defaults {
            try requireCanonicalIdentifier(
                id,
                invalid: Error.invalidChoiceID
            )

            guard defaults.insert(id).inserted else {
                throw Error.duplicateChoiceID(
                    id
                )
            }

            guard optionIDs.contains(id) else {
                throw Error.unknownDefaultChoiceID(
                    id
                )
            }
        }

        if let maximum = spec.upperBound,
           spec.defaults.count > maximum {
            throw Error.tooManySelections(
                maximum
            )
        }
    }

    static func requireSelectionBounds(
        _ spec: SurfaceChoice
    ) throws {
        let minimum = spec.minimum ?? 0

        guard minimum >= 0 else {
            throw Error.invalidSelectionBounds(
                minimum: minimum,
                maximum: spec.maximum
            )
        }

        if let maximum = spec.maximum {
            guard maximum >= minimum,
                  maximum <= spec.options.count
            else {
                throw Error.invalidSelectionBounds(
                    minimum: minimum,
                    maximum: maximum
                )
            }
        } else {
            guard minimum <= spec.options.count else {
                throw Error.invalidSelectionBounds(
                    minimum: minimum,
                    maximum: nil
                )
            }
        }
    }

    static func requireTextConstraint(
        _ constraint: SurfaceTextInput.Constraint?
    ) throws {
        guard let constraint else {
            return
        }

        if let minimum = constraint.minimumLength,
           minimum < 0 {
            throw Error.invalidTextBounds(
                minimum: minimum,
                maximum: constraint.maximumLength
            )
        }

        if let maximum = constraint.maximumLength,
           maximum < 0 {
            throw Error.invalidTextBounds(
                minimum: constraint.minimumLength,
                maximum: maximum
            )
        }

        if let minimum = constraint.minimumLength,
           let maximum = constraint.maximumLength,
           minimum > maximum {
            throw Error.invalidTextBounds(
                minimum: minimum,
                maximum: maximum
            )
        }
    }

    static func requireCanonicalIdentifier(
        _ value: String,
        invalid: (String) -> Error
    ) throws {
        let trimmed = value.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !trimmed.isEmpty,
              trimmed == value
        else {
            throw invalid(
                value
            )
        }
    }

    static func text(
        _ value: String,
        constraint: SurfaceTextInput.Constraint?
    ) throws -> String {
        let trimmed = value.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        let constraint = constraint ?? .init()

        if trimmed.isEmpty {
            guard constraint.allowsEmpty else {
                throw Error.emptyTextAnswer
            }

            return ""
        }

        if let minimum = constraint.minimumLength,
           trimmed.count < minimum {
            throw Error.textTooShort(
                minimum
            )
        }

        if let maximum = constraint.maximumLength,
           trimmed.count > maximum {
            throw Error.textTooLong(
                maximum
            )
        }

        return trimmed
    }

    static func choice(
        _ answer: SurfaceChoice.Answer,
        spec: SurfaceChoice
    ) throws -> SurfaceChoice.Answer {
        let known = Set(
            spec.options.map(\.id)
        )
        var seen: Set<String> = []

        for rawID in answer.selected {
            let id = rawID.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            guard !id.isEmpty else {
                continue
            }

            guard known.contains(id) else {
                throw Error.unknownChoiceID(
                    id
                )
            }

            seen.insert(id)
        }

        // Option order, not answer order, so every peripheral returns the same answer.
        let selected = spec.options
            .map(\.id)
            .filter(seen.contains)

        if let rawCustom = answer.custom {
            guard spec.rule == .one,
                  spec.allowsCustomValue
            else {
                throw Error.customValueNotAllowed
            }

            guard selected.isEmpty else {
                throw Error.tooManySelections(
                    1
                )
            }

            let custom = rawCustom.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            guard !custom.isEmpty else {
                throw Error.emptyCustomValue
            }

            return .custom(
                custom
            )
        }

        guard selected.count >= spec.lowerBound else {
            throw Error.tooFewSelections(
                spec.lowerBound
            )
        }

        if let maximum = spec.upperBound,
           selected.count > maximum {
            throw Error.tooManySelections(
                maximum
            )
        }

        return .init(
            selected: selected
        )
    }

    static func form(
        _ answer: SurfaceForm.Answer,
        spec: SurfaceForm
    ) throws -> SurfaceForm.Answer {
        let known = Set(
            spec.fields.map(\.id)
        )

        for id in answer.values.keys where !known.contains(id) {
            throw Error.unknownFieldID(
                id
            )
        }

        var values: [String: String] = [:]

        for field in spec.fields {
            let rawValue: String

            if let provided = answer.values[field.id] {
                rawValue = provided
            } else if let defaultText = field.defaultText {
                rawValue = defaultText
            } else {
                guard field.requirement == .optional else {
                    throw Error.missingRequiredField(
                        field.id
                    )
                }

                continue
            }

            // An optional field left empty has no value to check.
            if field.requirement == .optional,
               rawValue.allSatisfy(\.isWhitespace)
            {
                values[field.id] = ""
                continue
            }

            values[field.id] = try text(
                rawValue,
                constraint: field.constraint
            )
        }

        return .init(
            values: values
        )
    }
}
