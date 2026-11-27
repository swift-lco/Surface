public extension SurfaceInput {
    enum Key:
        Sendable,
        Codable,
        Hashable,
        CustomStringConvertible
    {
        case up
        case down
        case left
        case right
        case home
        case end
        case pageUp
        case pageDown
        case insert
        case delete

        case enter
        case escape
        case backspace
        case tab
        case space
        case controlSpace

        /// A control chord, with the letter uppercased (`control("C")`).
        case control(String)
        case char(String)
        /// Bytes or a code the decoder did not recognize; empty when there are none.
        case unknown([UInt8])

        public var description: String {
            switch self {
            case .up:
                return "up"

            case .down:
                return "down"

            case .left:
                return "left"

            case .right:
                return "right"

            case .home:
                return "home"

            case .end:
                return "end"

            case .pageUp:
                return "pageUp"

            case .pageDown:
                return "pageDown"

            case .insert:
                return "insert"

            case .delete:
                return "delete"

            case .enter:
                return "enter"

            case .escape:
                return "escape"

            case .backspace:
                return "backspace"

            case .tab:
                return "tab"

            case .space:
                return "space"

            case .controlSpace:
                return "controlSpace"

            case .control(let key):
                return "control(\(key))"

            case .char(let key):
                return "char(\(key))"

            case .unknown(let bytes):
                return "unknown(\(bytes.map(String.init).joined(separator: ",")))"
            }
        }

        public var isExitLike: Bool {
            switch self {
            case .escape, .control("C"), .control("D"):
                return true

            default:
                return false
            }
        }
    }

    struct Modifiers:
        OptionSet,
        Sendable,
        Codable,
        Hashable
    {
        public let rawValue: UInt16

        public init(
            rawValue: UInt16
        ) {
            self.rawValue = rawValue
        }

        public static let shift = Self(
            rawValue: 1 << 0
        )
        public static let option = Self(
            rawValue: 1 << 1
        )
        public static let control = Self(
            rawValue: 1 << 2
        )
        public static let command = Self(
            rawValue: 1 << 3
        )
        public static let hyper = Self(
            rawValue: 1 << 4
        )
        public static let meta = Self(
            rawValue: 1 << 5
        )
        public static let capsLock = Self(
            rawValue: 1 << 6
        )
        public static let numLock = Self(
            rawValue: 1 << 7
        )
    }

    struct Stroke:
        Sendable,
        Codable,
        Hashable
    {
        public var key: Key
        public var modifiers: Modifiers

        public init(
            key: Key,
            modifiers: Modifiers = []
        ) {
            self.key = key
            self.modifiers = modifiers
        }

        /// The stroke as one key, folding a control modifier into the key itself:
        /// control + `d` becomes `control("D")`, control + space `controlSpace`.
        /// Grammars that match on keys alone use this.
        public var chord: Key {
            guard modifiers.contains(
                .control
            ) else {
                return key
            }

            switch key {
            case .space:
                return .controlSpace

            case .char(let character):
                return .control(
                    character.uppercased()
                )

            default:
                return key
            }
        }
    }
}
