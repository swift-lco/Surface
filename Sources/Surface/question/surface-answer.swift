/// The answer to a `SurfaceQuestion`, typed by the question's kind.
public enum SurfaceAnswer:
    Sendable,
    Codable,
    Hashable
{
    case text(String)
    case choice(SurfaceChoice.Answer)
    case confirmation(Bool)
    case form(SurfaceForm.Answer)

    public var kind: SurfaceQuestion.Kind {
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

        switch try container.decode(SurfaceQuestion.Kind.self, forKey: .kind) {
        case .text:
            self = .text(
                try container.decode(String.self, forKey: .text)
            )

        case .choice:
            self = .choice(
                try container.decode(SurfaceChoice.Answer.self, forKey: .choice)
            )

        case .confirmation:
            self = .confirmation(
                try container.decode(Bool.self, forKey: .confirmation)
            )

        case .form:
            self = .form(
                try container.decode(SurfaceForm.Answer.self, forKey: .form)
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
