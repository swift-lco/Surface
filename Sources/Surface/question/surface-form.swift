import Schema

/// A structured set of textual fields.
public struct SurfaceForm:
    Sendable,
    Codable,
    Hashable,
    JSONSchemaProviding
{
    /// Fields presented to the user in the form.
    public var fields: [Field]

    /// Optional label for the form submission action.
    public var submitLabel: String?

    public init(
        fields: [Field],
        submitLabel: String? = nil
    ) {
        self.fields = fields
        self.submitLabel = submitLabel
    }

    public static var jsonschema: JSONSchema {
        JSONSchema.object(description: "Configuration for a structured form composed of textual fields.") {
            JSONSchema.Property(
                name: "fields",
                schema: [Field].jsonschema,
                required: true,
                description: "Fields presented to the user in the form."
            )
            JSONSchema.Property(
                name: "submitLabel",
                schema: Optional<String>.jsonschema,
                required: false,
                description: "Optional label for the form submission action."
            )
        }
    }
}

public extension SurfaceForm {
    /// The submitted values by field identifier.
    struct Answer:
        Sendable,
        Codable,
        Hashable
    {
        public var values: [String: String]

        public init(
            values: [String: String]
        ) {
            self.values = values
        }
    }

    /// One textual field in a structured user-input form.
    struct Field:
        Sendable,
        Codable,
        Hashable,
        Identifiable,
        JSONSchemaProviding
    {
        /// Stable identifier used to associate the returned value with this field.
        public var id: String

        /// Human-readable label shown for this field.
        public var label: String

        /// Placeholder shown before the user enters text.
        public var placeholder: String?

        /// Initial text offered for this field, if any.
        public var defaultText: String?

        /// Whether this field should support multiline text entry.
        public var multiline: Bool

        /// Whether the user must provide this field.
        public var requirement: SurfaceQuestion.Requirement

        /// Optional validation constraints for the field value.
        public var constraint: SurfaceTextInput.Constraint?

        /// Additional application-defined metadata.
        public var metadata: [String: String]

        public static var jsonschema: JSONSchema {
            .object(
                properties: [
                    .init(
                        name: "id",
                        schema: String.jsonschema,
                        required: true,
                        description: "Stable identifier used to associate the returned value with this field."
                    ),
                    .init(
                        name: "label",
                        schema: String.jsonschema,
                        required: true,
                        description: "Human-readable label shown for this field."
                    ),
                    .init(
                        name: "placeholder",
                        schema: String.jsonschema,
                        description: "Placeholder shown before the user enters text."
                    ),
                    .init(
                        name: "defaultText",
                        schema: String.jsonschema,
                        description: "Initial text offered for this field, if any."
                    ),
                    .init(
                        name: "multiline",
                        schema: Bool.jsonschema,
                        description: "Whether this field should support multiline text entry. Defaults to false when omitted."
                    ),
                    .init(
                        name: "requirement",
                        schema: SurfaceQuestion.Requirement.jsonschema,
                        description: "Whether the user must provide this field. Defaults to required when omitted."
                    ),
                    .init(
                        name: "validation",
                        schema: SurfaceTextInput.Constraint.jsonschema,
                        description: "Optional validation constraints for the field value."
                    ),
                    .init(
                        name: "metadata",
                        schema: [String: String].jsonschema,
                        description: "Additional application-defined metadata."
                    ),
                ],
                additionalProperties: .disallowed
            )
        }

        private enum CodingKeys: String, CodingKey {
            case id
            case label
            case placeholder
            case defaultText
            case multiline
            case requirement
            case validation
            case metadata
        }

        private struct LegacyConstraintRequirement: Decodable {
            let required: Bool?
        }

        public init(
            id: String,
            label: String,
            placeholder: String? = nil,
            defaultText: String? = nil,
            multiline: Bool = false,
            requirement: SurfaceQuestion.Requirement = .required,
            constraint: SurfaceTextInput.Constraint? = nil,
            metadata: [String: String] = [:]
        ) {
            self.id = id
            self.label = label
            self.placeholder = placeholder
            self.defaultText = defaultText
            self.multiline = multiline
            self.requirement = requirement
            self.constraint = constraint
            self.metadata = metadata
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

            let legacy = try container.decodeIfPresent(
                LegacyConstraintRequirement.self,
                forKey: .validation
            )

            requirement = try container.decodeIfPresent(
                SurfaceQuestion.Requirement.self,
                forKey: .requirement
            ) ?? (legacy?.required == false ? .optional : .required)
            constraint = try container.decodeIfPresent(
                SurfaceTextInput.Constraint.self,
                forKey: .validation
            )
            metadata = try container.decodeIfPresent(
                [String: String].self,
                forKey: .metadata
            ) ?? [:]
        }

        public func encode(
            to encoder: any Encoder
        ) throws {
            var container = encoder.container(
                keyedBy: CodingKeys.self
            )

            try container.encode(
                id,
                forKey: .id
            )
            try container.encode(
                label,
                forKey: .label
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
            try container.encode(
                requirement,
                forKey: .requirement
            )
            try container.encodeIfPresent(
                constraint,
                forKey: .validation
            )
            try container.encode(
                metadata,
                forKey: .metadata
            )
        }
    }
}
