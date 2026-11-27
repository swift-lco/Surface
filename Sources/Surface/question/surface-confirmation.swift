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

    public init(
        defaultValue: Bool? = nil,
        confirmLabel: String = "Confirm",
        cancelLabel: String = "Cancel"
    ) {
        self.defaultValue = defaultValue
        self.confirmLabel = confirmLabel
        self.cancelLabel = cancelLabel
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
        }
    }
}
