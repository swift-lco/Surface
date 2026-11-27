import Schema

/// Configuration for free-form textual user input.
public struct SurfaceTextInput:
    Sendable,
    Codable,
    Hashable,
    JSONSchemaProviding
{
    /// Placeholder shown before the user enters text.
    public var placeholder: String?

    /// Initial text offered to the user, if any.
    public var defaultText: String?

    /// Whether the interface should support multiline text entry.
    public var multiline: Bool

    /// Optional validation constraints for the submitted text.
    public var constraint: Constraint?

    public static var jsonschema: JSONSchema {
        .object(
            properties: [
                .init(
                    name: "placeholder",
                    schema: String.jsonschema,
                    description: "Placeholder shown before the user enters text."
                ),
                .init(
                    name: "defaultText",
                    schema: String.jsonschema,
                    description: "Initial text offered to the user, if any."
                ),
                .init(
                    name: "multiline",
                    schema: Bool.jsonschema,
                    description: "Whether the interface should support multiline text entry. Defaults to false when omitted."
                ),
                .init(
                    name: "validation",
                    schema: Constraint.jsonschema,
                    description: "Optional validation constraints for the submitted text."
                ),
            ],
            additionalProperties: .disallowed
        )
    }

    private enum CodingKeys: String, CodingKey {
        case placeholder
        case defaultText
        case multiline
        case validation
    }

    public init(
        placeholder: String? = nil,
        defaultText: String? = nil,
        multiline: Bool = false,
        constraint: Constraint? = nil
    ) {
        self.placeholder = placeholder
        self.defaultText = defaultText
        self.multiline = multiline
        self.constraint = constraint
    }

    public init(
        from decoder: any Decoder
    ) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )

        placeholder = try container.decodeIfPresent(
            String.self,
            forKey: .placeholder
        )
        defaultText = try container.decodeIfPresent(
            String.self,
            forKey: .defaultText
        )
        multiline = try container.decodeIfPresent(
            Bool.self,
            forKey: .multiline
        ) ?? false
        constraint = try container.decodeIfPresent(
            Constraint.self,
            forKey: .validation
        )
    }

    public func encode(
        to encoder: any Encoder
    ) throws {
        var container = encoder.container(
            keyedBy: CodingKeys.self
        )

        try container.encodeIfPresent(
            placeholder,
            forKey: .placeholder
        )
        try container.encodeIfPresent(
            defaultText,
            forKey: .defaultText
        )
        try container.encode(
            multiline,
            forKey: .multiline
        )
        try container.encodeIfPresent(
            constraint,
            forKey: .validation
        )
    }
}

public extension SurfaceTextInput {
    /// Validation constraints applied to textual user input.
    struct Constraint:
        Sendable,
        Codable,
        Hashable,
        JSONSchemaProviding
    {
        /// Whether an empty textual value is accepted.
        public var allowsEmpty: Bool

        /// Minimum accepted character count, if constrained.
        public var minimumLength: Int?

        /// Maximum accepted character count, if constrained.
        public var maximumLength: Int?

        /// Human-readable description of any content pattern the value should satisfy.
        public var patternDescription: String?

        public static var jsonschema: JSONSchema {
            .object(
                properties: [
                    .init(
                        name: "allowsEmpty",
                        schema: Bool.jsonschema,
                        description: "Whether an empty textual value is accepted. Defaults to false when omitted."
                    ),
                    .init(
                        name: "minimumLength",
                        schema: Int.jsonschema,
                        description: "Minimum accepted character count, if constrained."
                    ),
                    .init(
                        name: "maximumLength",
                        schema: Int.jsonschema,
                        description: "Maximum accepted character count, if constrained."
                    ),
                    .init(
                        name: "patternDescription",
                        schema: String.jsonschema,
                        description: "Human-readable description of any content pattern the value should satisfy."
                    ),
                ],
                additionalProperties: .disallowed
            )
        }

        private enum CodingKeys: String, CodingKey {
            case allowsEmpty
            case required
            case minimumLength
            case maximumLength
            case patternDescription
        }

        public init(
            allowsEmpty: Bool = false,
            minimumLength: Int? = nil,
            maximumLength: Int? = nil,
            patternDescription: String? = nil
        ) {
            self.allowsEmpty = allowsEmpty
            self.minimumLength = minimumLength
            self.maximumLength = maximumLength
            self.patternDescription = patternDescription
        }

        public init(
            from decoder: any Decoder
        ) throws {
            let container = try decoder.container(
                keyedBy: CodingKeys.self
            )

            if let allowsEmpty = try container.decodeIfPresent(
                Bool.self,
                forKey: .allowsEmpty
            ) {
                self.allowsEmpty = allowsEmpty
            } else if let legacyRequired = try container.decodeIfPresent(
                Bool.self,
                forKey: .required
            ) {
                self.allowsEmpty = !legacyRequired
            } else {
                self.allowsEmpty = false
            }

            minimumLength = try container.decodeIfPresent(
                Int.self,
                forKey: .minimumLength
            )
            maximumLength = try container.decodeIfPresent(
                Int.self,
                forKey: .maximumLength
            )
            patternDescription = try container.decodeIfPresent(
                String.self,
                forKey: .patternDescription
            )
        }

        public func encode(
            to encoder: any Encoder
        ) throws {
            var container = encoder.container(
                keyedBy: CodingKeys.self
            )

            try container.encode(
                allowsEmpty,
                forKey: .allowsEmpty
            )
            try container.encodeIfPresent(
                minimumLength,
                forKey: .minimumLength
            )
            try container.encodeIfPresent(
                maximumLength,
                forKey: .maximumLength
            )
            try container.encodeIfPresent(
                patternDescription,
                forKey: .patternDescription
            )
        }
    }
}
