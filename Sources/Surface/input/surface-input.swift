/// One decoded input event from a device: a key, a key with modifiers, a paste or a
/// pointer event. Each target decodes its own raw events into this (Terminal from
/// bytes, SwiftUI from `NSEvent`); bindings and behaviour only ever see this type.
public enum SurfaceInput:
    Sendable,
    Codable,
    Hashable
{
    case key(Key)
    case stroke(Stroke)
    case paste(String)
    case pointer(Pointer)

    /// The event as a stroke; `nil` for paste and pointer events.
    public var stroke: Stroke? {
        switch self {
        case .key(let key):
            return Stroke(
                key: key
            )

        case .stroke(let stroke):
            return stroke

        case .paste, .pointer:
            return nil
        }
    }

    /// The event reduced to a bare key, for handlers that predate strokes. A paste
    /// becomes its text as a character and a pointer event an empty `unknown`.
    public var legacyKey: Key {
        switch self {
        case .key(let key):
            return key

        case .stroke(let stroke):
            return stroke.key

        case .paste(let text):
            return .char(
                text
            )

        case .pointer:
            return .unknown([])
        }
    }
}
