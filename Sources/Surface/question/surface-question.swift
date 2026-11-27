import Schema

/// What a question asks for: free text, a choice, a confirmation or a form. Every
/// peripheral answers it through the same validation (`validate()`, `refine(_:)`),
/// whether the answer comes from keys, a pointer, voice or a model.
public enum SurfaceQuestion:
    Sendable,
    Codable,
    Hashable,
    JSONSchemaProviding
{
    /// Free-form text. Encode its configuration under `text`.
    case text(SurfaceTextInput)

    /// One or several declared options. Encode its configuration under `choice`.
    case choice(SurfaceChoice)

    /// A boolean confirmation. Encode its configuration under `confirmation`.
    case confirmation(SurfaceConfirmation)

    /// A structured set of textual fields. Encode its configuration under `form`.
    case form(SurfaceForm)

    public enum Kind:
        String,
        Sendable,
        Codable,
        Hashable,
        CaseIterable
    {
        case text
        case choice
        case confirmation
        case form
    }

    public var kind: Kind {
        switch self {
        case .text:
            return .text

        case .choice:
            return .choice

        case .confirmation:
            return .confirmation

        case .form:
            return .form
        }
    }

    public static var jsonschema: JSONSchema {
        JSONSchema(
            form: .oneOf([
                variant(
                    kind: .text,
                    schema: SurfaceTextInput.jsonschema,
                    description: "Configuration for free-form textual input."
                ),
                variant(
                    kind: .choice,
                    schema: SurfaceChoice.jsonschema,
                    description: "Configuration for choosing one or several declared options."
                ),
                variant(
                    kind: .confirmation,
                    schema: SurfaceConfirmation.jsonschema,
                    description: "Configuration for a boolean confirmation."
                ),
                variant(
                    kind: .form,
                    schema: SurfaceForm.jsonschema,
                    description: "Configuration for a structured form."
                ),
            ]),
            description: """
            Semantic question specification. The `kind` discriminator must be one of `text`, `choice`, `confirmation`, or `form`, and the matching payload must use the same-named property. A choice of one or several options is `choice` with `rule` `one` or `many`. Presentation controls such as `text_field` and `radio_list` belong to `presentation.preferredControl` and are not valid `kind` values.
            """
        )
    }

    private static func variant(
        kind: Kind,
        schema: JSONSchema,
        description: String
    ) -> JSONSchema {
        .object(
            properties: [
                .init(
                    name: "kind",
                    schema: .string(
                        cases: [
                            kind.rawValue,
                        ]
                    ),
                    required: true,
                    description: "Semantic input kind for this branch."
                ),
                .init(
                    name: kind.rawValue,
                    schema: schema,
                    required: true,
                    description: description
                ),
            ],
            additionalProperties: .disallowed
        )
    }

    private enum CodingKeys: String, CodingKey {
        case kind
        case text
        case choice
        case confirmation
        case form
    }

    public init(
        from decoder: any Decoder
    ) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )

        switch try container.decode(Kind.self, forKey: .kind) {
        case .text:
            self = .text(
                try container.decode(SurfaceTextInput.self, forKey: .text)
            )

        case .choice:
            self = .choice(
                try container.decode(SurfaceChoice.self, forKey: .choice)
            )

        case .confirmation:
            self = .confirmation(
                try container.decode(SurfaceConfirmation.self, forKey: .confirmation)
            )

        case .form:
            self = .form(
                try container.decode(SurfaceForm.self, forKey: .form)
            )
        }
    }

    public func encode(
        to encoder: any Encoder
    ) throws {
        var container = encoder.container(
            keyedBy: CodingKeys.self
        )

        try container.encode(
            kind,
            forKey: .kind
        )

        switch self {
        case .text(let value):
            try container.encode(value, forKey: .text)

        case .choice(let value):
            try container.encode(value, forKey: .choice)

        case .confirmation(let value):
            try container.encode(value, forKey: .confirmation)

        case .form(let value):
            try container.encode(value, forKey: .form)
        }
    }
}

public extension SurfaceQuestion {
    /// Whether a question must be answered or may be skipped.
    enum Requirement:
        String,
        Sendable,
        Codable,
        Hashable,
        CaseIterable,
        JSONSchemaProviding
    {
        case required
        case optional

        public static var jsonschema: JSONSchema {
            JSONSchema.string(
                description: nil,
                cases: ["required", "optional"]
            )
        }
    }

    /// Optional presentation hints. Presentation does not determine the question's kind.
    struct Presentation:
        Sendable,
        Codable,
        Hashable,
        JSONSchemaProviding
    {
        /// Optional title shown with the request.
        public var title: String?

        /// Optional explanatory help shown with the request.
        public var help: String?

        /// Preferred visual control. This is presentation-only and does not determine the question's kind.
        public var preferredControl: Control?

        /// Preferred ordering for options or form fields.
        public var ordering: Ordering

        public init(
            title: String? = nil,
            help: String? = nil,
            preferredControl: Control? = nil,
            ordering: Ordering = .provided
        ) {
            self.title = title
            self.help = help
            self.preferredControl = preferredControl
            self.ordering = ordering
        }

        public static var jsonschema: JSONSchema {
            JSONSchema.object(description: "Optional presentation hints for rendering a semantic user-input request.\nPresentation does not determine the question's kind.") {
                JSONSchema.Property(
                    name: "title",
                    schema: Optional<String>.jsonschema,
                    required: false,
                    description: "Optional title shown with the request."
                )
                JSONSchema.Property(
                    name: "help",
                    schema: Optional<String>.jsonschema,
                    required: false,
                    description: "Optional explanatory help shown with the request."
                )
                JSONSchema.Property(
                    name: "preferredControl",
                    schema: Optional<Control>.jsonschema,
                    required: false,
                    description: "Preferred visual control. This is presentation-only and does not determine the question's kind."
                )
                JSONSchema.Property(
                    name: "ordering",
                    schema: Ordering.jsonschema,
                    required: true,
                    description: "Preferred ordering for options or form fields."
                )
            }
        }

        /// Presentation-only control hint. Values such as `text_field` and `text_area`
        /// are not question kinds.
        public enum Control:
            String,
            Sendable,
            Codable,
            Hashable,
            CaseIterable,
            JSONSchemaProviding
        {
            case text_field
            case text_area
            case radio_list
            case checkbox_list
            case confirmation
            case form

            public static var jsonschema: JSONSchema {
                JSONSchema.string(
                    description: "Presentation-only control hint for rendering user input.\nValues such as `text_field` and `text_area` are not question kinds.",
                    cases: allCases.map(\.rawValue)
                )
            }
        }

        /// Presentation ordering applied without changing the question's kind.
        public enum Ordering:
            String,
            Sendable,
            Codable,
            Hashable,
            CaseIterable,
            JSONSchemaProviding
        {
            case provided
            case alphabetical
            case grouped

            public static var jsonschema: JSONSchema {
                JSONSchema.string(
                    description: "Presentation ordering applied without changing the semantic input kind.",
                    cases: allCases.map(\.rawValue)
                )
            }
        }
    }
}
