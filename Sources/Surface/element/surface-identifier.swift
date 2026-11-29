/// Names one element, item or action within a surface: a choice option, a form
/// field, a tree node, a button. Stable across updates, so state (the cursor,
/// the selection, expanded nodes) follows the thing rather than its position.
public struct SurfaceIdentifier:
    RawRepresentable,
    Sendable,
    Codable,
    Hashable,
    Comparable,
    ExpressibleByStringLiteral,
    CustomStringConvertible
{
    public var rawValue: String

    public init(
        rawValue: String
    ) {
        self.rawValue = rawValue
    }

    public init(
        _ rawValue: String
    ) {
        self.rawValue = rawValue
    }

    public init(
        stringLiteral value: String
    ) {
        self.rawValue = value
    }

    public var description: String {
        rawValue
    }

    public static func < (
        lhs: Self,
        rhs: Self
    ) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public init(
        from decoder: any Decoder
    ) throws {
        rawValue = try decoder.singleValueContainer().decode(
            String.self
        )
    }

    public func encode(
        to encoder: any Encoder
    ) throws {
        var container = encoder.singleValueContainer()
        try container.encode(
            rawValue
        )
    }
}
