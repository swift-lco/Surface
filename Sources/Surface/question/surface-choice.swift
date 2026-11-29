import Schema

/// Choosing from declared options: exactly one (`rule: one`) or several
/// (`rule: many`, within `minimum` and `maximum`).
public struct SurfaceChoice:
    Sendable,
    Codable,
    Hashable,
    JSONSchemaProviding
{
    public enum Rule:
        String,
        Sendable,
        Codable,
        Hashable,
        CaseIterable
    {
        /// Exactly one option, or a custom value when allowed.
        case one
        /// Any number of options within the bounds.
        case many
    }

    /// Options available to the user.
    public var options: [Option]

    /// How many options the answer holds.
    public var rule: Rule

    /// Option identifiers selected initially: at most one for `one`.
    public var defaults: [String]

    /// Minimum number of options to select; `many` only, zero when omitted.
    public var minimum: Int?

    /// Maximum number of options to select; `many` only, no maximum when omitted.
    public var maximum: Int?

    /// Whether the user may answer with a value no option represents; `one` only.
    public var allowsCustomValue: Bool

    public init(
        options: [Option],
        rule: Rule = .one,
        defaults: [String] = [],
        minimum: Int? = nil,
        maximum: Int? = nil,
        allowsCustomValue: Bool = false
    ) {
        self.options = options
        self.rule = rule
        self.defaults = defaults
        self.minimum = minimum
        self.maximum = maximum
        self.allowsCustomValue = allowsCustomValue
    }

    /// The least number of options an answer selects.
    public var lowerBound: Int {
        switch rule {
        case .one:
            return 1

        case .many:
            return minimum ?? 0
        }
    }

    /// The most options an answer selects, if bounded.
    public var upperBound: Int? {
        switch rule {
        case .one:
            return 1

        case .many:
            return maximum
        }
    }

    public static var jsonschema: JSONSchema {
        .object(
            description: "Configuration for choosing from declared options: exactly one with `rule` `one`, several with `rule` `many`.",
            properties: [
                .init(
                    name: "options",
                    schema: [Option].jsonschema,
                    required: true,
                    description: "Options available to the user."
                ),
                .init(
                    name: "rule",
                    schema: .string(
                        cases: Rule.allCases.map(\.rawValue),
                        caseDescriptions: [
                            "one": "Exactly one option, or a custom value when allowsCustomValue is true.",
                            "many": "Any number of options between minimum and maximum.",
                        ]
                    ),
                    description: "How many options the answer holds. Defaults to one when omitted."
                ),
                .init(
                    name: "defaults",
                    schema: [String].jsonschema,
                    description: "Option identifiers selected initially; at most one for rule one."
                ),
                .init(
                    name: "minimum",
                    schema: Int.jsonschema,
                    description: "Minimum number of options to select. Rule many only; zero when omitted."
                ),
                .init(
                    name: "maximum",
                    schema: Int.jsonschema,
                    description: "Maximum number of options to select. Rule many only; unbounded when omitted."
                ),
                .init(
                    name: "allowsCustomValue",
                    schema: Bool.jsonschema,
                    description: "Whether the user may answer with a value no option represents. Rule one only; false when omitted."
                ),
            ],
            additionalProperties: .disallowed
        )
    }

    private enum CodingKeys: String, CodingKey {
        case options
        case rule
        case defaults
        case minimum
        case maximum
        case allowsCustomValue
    }

    public init(
        from decoder: any Decoder
    ) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )

        options = try container.decode(
            [Option].self,
            forKey: .options
        )
        rule = try container.decodeIfPresent(
            Rule.self,
            forKey: .rule
        ) ?? .one
        defaults = try container.decodeIfPresent(
            [String].self,
            forKey: .defaults
        ) ?? []
        minimum = try container.decodeIfPresent(
            Int.self,
            forKey: .minimum
        )
        maximum = try container.decodeIfPresent(
            Int.self,
            forKey: .maximum
        )
        allowsCustomValue = try container.decodeIfPresent(
            Bool.self,
            forKey: .allowsCustomValue
        ) ?? false
    }

    public func encode(
        to encoder: any Encoder
    ) throws {
        var container = encoder.container(
            keyedBy: CodingKeys.self
        )

        try container.encode(
            options,
            forKey: .options
        )
        try container.encode(
            rule,
            forKey: .rule
        )
        try container.encode(
            defaults,
            forKey: .defaults
        )
        try container.encodeIfPresent(
            minimum,
            forKey: .minimum
        )
        try container.encodeIfPresent(
            maximum,
            forKey: .maximum
        )
        try container.encode(
            allowsCustomValue,
            forKey: .allowsCustomValue
        )
    }
}

public extension SurfaceChoice {
    /// One option that may be presented to the user.
    struct Option:
        Sendable,
        Codable,
        Hashable,
        Identifiable,
        JSONSchemaProviding
    {
        /// Stable identifier used when returning this option.
        public var id: String

        /// Human-readable label shown to the user.
        public var label: String

        /// Semantic value represented by the option.
        public var value: String

        /// Additional explanation associated with the option.
        public var description: String?

        /// Whether this option should initially be selected.
        public var isDefault: Bool

        /// Whether selecting this option represents a destructive action.
        public var isDestructive: Bool

        /// What the option looks like or does, shown while it is current: a
        /// mockup, code, a diff, a passage. A projection without room for it
        /// shows it below the option or leaves it out.
        public var preview: SurfaceContent?

        /// Additional application-defined metadata.
        public var metadata: [String: String]

        public init(
            id: String,
            label: String,
            value: String,
            description: String? = nil,
            isDefault: Bool = false,
            isDestructive: Bool = false,
            preview: SurfaceContent? = nil,
            metadata: [String: String] = [:]
        ) {
            self.id = id
            self.label = label
            self.value = value
            self.description = description
            self.isDefault = isDefault
            self.isDestructive = isDestructive
            self.preview = preview
            self.metadata = metadata
        }

        private enum CodingKeys: String, CodingKey {
            case id
            case label
            case value
            case description
            case isDefault
            case isDestructive
            case preview
            case metadata
        }

        public init(
            from decoder: any Decoder
        ) throws {
            let container = try decoder.container(
                keyedBy: CodingKeys.self
            )

            id = try container.decode(
                String.self,
                forKey: .id
            )
            label = try container.decode(
                String.self,
                forKey: .label
            )
            value = try container.decode(
                String.self,
                forKey: .value
            )
            description = try container.decodeIfPresent(
                String.self,
                forKey: .description
            )
            isDefault = try container.decodeIfPresent(
                Bool.self,
                forKey: .isDefault
            ) ?? false
            isDestructive = try container.decodeIfPresent(
                Bool.self,
                forKey: .isDestructive
            ) ?? false
            preview = try container.decodeIfPresent(
                SurfaceContent.self,
                forKey: .preview
            )
            metadata = try container.decodeIfPresent(
                [String: String].self,
                forKey: .metadata
            ) ?? [:]
        }

        public static var jsonschema: JSONSchema {
            JSONSchema.object(description: "One semantic option that may be presented to the user.") {
                JSONSchema.Property(
                    name: "id",
                    schema: String.jsonschema,
                    required: true,
                    description: "Stable identifier used when returning this option."
                )
                JSONSchema.Property(
                    name: "label",
                    schema: String.jsonschema,
                    required: true,
                    description: "Human-readable label shown to the user."
                )
                JSONSchema.Property(
                    name: "value",
                    schema: String.jsonschema,
                    required: true,
                    description: "Semantic value represented by the option."
                )
                JSONSchema.Property(
                    name: "description",
                    schema: Optional<String>.jsonschema,
                    required: false,
                    description: "Additional explanation associated with the option."
                )
                JSONSchema.Property(
                    name: "isDefault",
                    schema: Bool.jsonschema,
                    required: false,
                    description: "Whether this option should initially be selected. False when omitted."
                )
                JSONSchema.Property(
                    name: "isDestructive",
                    schema: Bool.jsonschema,
                    required: false,
                    description: "Whether selecting this option represents a destructive action. False when omitted."
                )
                JSONSchema.Property(
                    name: "preview",
                    schema: SurfaceContent.jsonschema,
                    required: false,
                    description: "What the option looks like or does, shown while the option is current: a mockup (preformatted), code, a diff or prose. Use it when comparing options needs more than a label, such as layouts or code changes."
                )
                JSONSchema.Property(
                    name: "metadata",
                    schema: [String: String].jsonschema,
                    required: false,
                    description: "Additional application-defined metadata. Empty when omitted."
                )
            }
        }
    }

    /// The selected options, or a custom value for `rule: one`.
    struct Answer:
        Sendable,
        Codable,
        Hashable
    {
        /// Identifiers of the selected options, in option order.
        public var selected: [String]

        /// A value no option represents; only with `allowsCustomValue`.
        public var custom: String?

        public init(
            selected: [String] = [],
            custom: String? = nil
        ) {
            self.selected = selected
            self.custom = custom
        }

        private enum CodingKeys: String, CodingKey {
            case selected
            case custom
        }

        public init(
            from decoder: any Decoder
        ) throws {
            let container = try decoder.container(
                keyedBy: CodingKeys.self
            )

            selected = try container.decodeIfPresent(
                [String].self,
                forKey: .selected
            ) ?? []
            custom = try container.decodeIfPresent(
                String.self,
                forKey: .custom
            )
        }

        public static func option(
            _ id: String
        ) -> Self {
            .init(
                selected: [id]
            )
        }

        public static func custom(
            _ value: String
        ) -> Self {
            .init(
                custom: value
            )
        }
    }
}
