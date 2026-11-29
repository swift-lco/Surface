import Schema

/// A piece of content to look at: prose, preformatted text (a mockup, a table
/// drawn in text), code, or a unified diff. The projection decides how each
/// format is drawn; the text is the content's own, never pre-styled.
public struct SurfaceContent:
    Sendable,
    Codable,
    Hashable,
    JSONSchemaProviding
{
    public enum Format:
        String,
        Sendable,
        Codable,
        Hashable,
        CaseIterable
    {
        /// Wrapped running text; Markdown-like emphasis is left to the projection.
        case prose
        /// Drawn exactly as written, in a fixed-width face: mockups, boxes, tables.
        case preformatted
        /// Source code, in `language` when given.
        case code
        /// A unified diff: lines starting `+`, `-`, ` ` and `@@` hunk headers.
        case diff
    }

    public var format: Format
    public var text: String
    /// The code's language (`swift`, `json`); `code` only.
    public var language: String?

    public init(
        format: Format = .prose,
        text: String,
        language: String? = nil
    ) {
        self.format = format
        self.text = text
        self.language = language
    }

    public static func prose(
        _ text: String
    ) -> Self {
        .init(
            format: .prose,
            text: text
        )
    }

    public static func preformatted(
        _ text: String
    ) -> Self {
        .init(
            format: .preformatted,
            text: text
        )
    }

    public static func code(
        _ text: String,
        language: String? = nil
    ) -> Self {
        .init(
            format: .code,
            text: text,
            language: language
        )
    }

    public static func diff(
        _ text: String
    ) -> Self {
        .init(
            format: .diff,
            text: text
        )
    }

    /// The text as lines, without a trailing empty line.
    public var lines: [Substring] {
        var lines = text.split(
            separator: "\n",
            omittingEmptySubsequences: false
        )
        if lines.count > 1, lines.last?.isEmpty == true {
            lines.removeLast()
        }
        return lines
    }

    public static var jsonschema: JSONSchema {
        .object(
            description: "Content to look at. The text is shown as written; the format says how it is drawn.",
            properties: [
                .init(
                    name: "format",
                    schema: .string(
                        cases: Format.allCases.map(\.rawValue),
                        caseDescriptions: [
                            "prose": "Running text, wrapped to the available width.",
                            "preformatted": "Fixed-width text drawn exactly as written: mockups, boxes, tables.",
                            "code": "Source code, in `language` when given.",
                            "diff": "A unified diff with `+`, `-`, ` ` lines and `@@` hunk headers.",
                        ]
                    ),
                    description: "How the text is drawn. Defaults to prose when omitted."
                ),
                .init(
                    name: "text",
                    schema: String.jsonschema,
                    required: true,
                    description: "The content itself."
                ),
                .init(
                    name: "language",
                    schema: String.jsonschema,
                    description: "The code's language, such as swift or json. Format code only."
                ),
            ],
            additionalProperties: .disallowed
        )
    }

    private enum CodingKeys: String, CodingKey {
        case format
        case text
        case language
    }

    public init(
        from decoder: any Decoder
    ) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )

        format = try container.decodeIfPresent(
            Format.self,
            forKey: .format
        ) ?? .prose
        text = try container.decode(
            String.self,
            forKey: .text
        )
        language = try container.decodeIfPresent(
            String.self,
            forKey: .language
        )
    }
}
