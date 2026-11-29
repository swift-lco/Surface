import Schema

/// A yes-or-no confirmation.
public struct SurfaceConfirmation:
    Sendable,
    Codable,
    Hashable,
    JSONSchemaProviding
{
    /// Initially selected confirmation value, if any.
    public var defaultValue: Bool?

    /// Label shown for the affirmative action.
    public var confirmLabel: String

    /// Label shown for the negative action.
    public var cancelLabel: String

    /// Whether confirming destroys or discards something. A destructive
    /// confirmation always starts on the negative action, whatever
    /// `defaultValue` says, so Enter alone never confirms it.
    public var isDestructive: Bool

    public init(
        defaultValue: Bool? = nil,
        confirmLabel: String = "Confirm",
        cancelLabel: String = "Cancel",
        isDestructive: Bool = false
    ) {
        self.defaultValue = defaultValue
        self.confirmLabel = confirmLabel
        self.cancelLabel = cancelLabel
        self.isDestructive = isDestructive
    }

    private enum CodingKeys: String, CodingKey {
        case defaultValue
        case confirmLabel
        case cancelLabel
        case isDestructive
    }

    public init(
        from decoder: any Decoder
    ) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )

        defaultValue = try container.decodeIfPresent(
            Bool.self,
            forKey: .defaultValue
        )
        confirmLabel = try container.decode(
            String.self,
            forKey: .confirmLabel
        )
        cancelLabel = try container.decode(
            String.self,
            forKey: .cancelLabel
        )
        isDestructive = try container.decodeIfPresent(
            Bool.self,
            forKey: .isDestructive
        ) ?? false
    }

    public static var jsonschema: JSONSchema {
        JSONSchema.object(description: "Configuration for a boolean confirmation request.") {
            JSONSchema.Property(
                name: "defaultValue",
                schema: Optional<Bool>.jsonschema,
                required: false,
                description: "Initially selected confirmation value, if any."
            )
            JSONSchema.Property(
                name: "confirmLabel",
                schema: String.jsonschema,
                required: true,
                description: "Label shown for the affirmative action."
            )
            JSONSchema.Property(
                name: "cancelLabel",
                schema: String.jsonschema,
                required: true,
                description: "Label shown for the negative action."
            )
            JSONSchema.Property(
                name: "isDestructive",
                schema: Bool.jsonschema,
                required: false,
                description: "Whether confirming destroys or discards something; the negative action is then preselected. False when omitted."
            )
        }
    }
}
