public extension SurfaceBinding {
    /// Single inputs to intents: strokes, pointer events and spoken phrases, each
    /// bound per context and tagged with a group. A platform or app turns whole
    /// devices or groups off (`vim` keys, `pointer`), or rebinds entries; the
    /// table is data, so the same table can be shown as help.
    struct Table:
        SurfaceInterpreter
    {
        /// A named set of bindings that is switched on or off together.
        public struct Group:
            RawRepresentable,
            Sendable,
            Codable,
            Hashable,
            ExpressibleByStringLiteral
        {
            public var rawValue: String

            public init(
                rawValue: String
            ) {
                self.rawValue = rawValue
            }

            public init(
                stringLiteral value: String
            ) {
                self.rawValue = value
            }

            /// Arrows, Home/End, PgUp/PgDn, Tab, Enter, Escape, Space.
            public static let standard: Self = "standard"
            /// `h j k l`, `/`.
            public static let vim: Self = "vim"
            /// Ctrl-N, Ctrl-P, Ctrl-B, Ctrl-F, Ctrl-A, Ctrl-E.
            public static let emacs: Self = "emacs"
            /// Text editing keys in text inputs.
            public static let editing: Self = "editing"
            /// Pointer presses and scrolling.
            public static let pointer: Self = "pointer"
            /// Spoken phrases.
            public static let voice: Self = "voice"
        }

        /// What an entry listens for.
        public enum Trigger:
            Sendable,
            Hashable
        {
            case stroke(SurfaceInput.Stroke)
            case pointer(SurfaceInput.Pointer.Kind)
            /// A spoken phrase, matched case-insensitively after trimming.
            case phrase(String)

            public var device: SurfaceInput.Device {
                switch self {
                case .stroke:
                    return .keyboard

                case .pointer:
                    return .pointer

                case .phrase:
                    return .voice
                }
            }

            public static func key(
                _ key: SurfaceInput.Key,
                _ modifiers: SurfaceInput.Modifiers = []
            ) -> Self {
                .stroke(
                    SurfaceInput.Stroke(
                        key: key,
                        modifiers: modifiers
                    )
                )
            }
        }

        /// What an entry produces.
        public enum Effect:
            Sendable,
            Hashable
        {
            case intent(SurfaceIntent)
            /// Picks the item under the pointer (`hits` resolves it); nothing
            /// when no item is there.
            case pickUnderPointer
        }

        public struct Entry:
            Sendable,
            Hashable
        {
            public var trigger: Trigger
            public var effect: Effect
            /// The contexts the entry applies in; empty means every context.
            public var contexts: Swift.Set<SurfaceContext>
            public var group: Group

            public init(
                trigger: Trigger,
                effect: Effect,
                contexts: Swift.Set<SurfaceContext> = [],
                group: Group
            ) {
                self.trigger = trigger
                self.effect = effect
                self.contexts = contexts
                self.group = group
            }

            public func applies(
                in context: SurfaceContext
            ) -> Bool {
                contexts.isEmpty || contexts.contains(context)
            }
        }

        public var name: String
        public private(set) var entries: [Entry]
        public var disabledGroups: Swift.Set<Group>
        public var disabledDevices: Swift.Set<SurfaceInput.Device>
        /// Where items were last drawn; the projection replaces it after drawing.
        public var hits: SurfaceHitMap
        /// In a text context, printable keys and pastes that no entry binds are
        /// typed into the input.
        public var typesUnboundText: Bool

        public init(
            name: String,
            entries: [Entry] = [],
            disabledGroups: Swift.Set<Group> = [],
            disabledDevices: Swift.Set<SurfaceInput.Device> = [],
            typesUnboundText: Bool = true
        ) {
            self.name = name
            self.entries = entries
            self.disabledGroups = disabledGroups
            self.disabledDevices = disabledDevices
            self.hits = SurfaceHitMap()
            self.typesUnboundText = typesUnboundText
        }

        /// Adds a binding. A later binding for the same trigger and context
        /// overrides an earlier one, so apps layer theirs over the defaults.
        public mutating func bind(
            _ trigger: Trigger,
            to effect: Effect,
            in contexts: Swift.Set<SurfaceContext> = [],
            group: Group
        ) {
            entries.append(
                Entry(
                    trigger: trigger,
                    effect: effect,
                    contexts: contexts,
                    group: group
                )
            )
        }

        public mutating func bind(
            _ trigger: Trigger,
            to intent: SurfaceIntent,
            in contexts: Swift.Set<SurfaceContext> = [],
            group: Group
        ) {
            bind(
                trigger,
                to: .intent(intent),
                in: contexts,
                group: group
            )
        }

        /// Removes every binding of `trigger`, or only those in `context`.
        public mutating func unbind(
            _ trigger: Trigger,
            in context: SurfaceContext? = nil
        ) {
            entries.removeAll { entry in
                entry.trigger == trigger
                    && (context.map { entry.contexts.isEmpty || entry.contexts.contains($0) } ?? true)
            }
        }

        public func isEnabled(
            _ entry: Entry
        ) -> Bool {
            !disabledGroups.contains(entry.group)
                && !disabledDevices.contains(entry.trigger.device)
        }

        /// The enabled entries for a context, as help shows them.
        public func entries(
            in context: SurfaceContext
        ) -> [Entry] {
            entries.filter { isEnabled($0) && $0.applies(in: context) }
        }

        public mutating func interpret(
            _ input: SurfaceInput,
            in context: SurfaceContext,
            at time: UInt64
        ) -> SurfaceInterpretation {
            guard !disabledDevices.contains(input.device) else {
                return .passthrough
            }

            switch input {
            case .key,
                 .stroke:
                guard let stroke = input.stroke else {
                    return .passthrough
                }
                if let effect = effect(for: .stroke(stroke), in: context)
                    ?? effect(for: .key(stroke.chord), in: context)
                {
                    return interpretation(of: effect, at: nil)
                }
                if context == .text,
                   typesUnboundText,
                   stroke.modifiers.isSubset(of: [.shift]),
                   let text = Self.typedText(stroke.key)
                {
                    return .intent(
                        .edit(.insert(text))
                    )
                }
                return .passthrough

            case .paste(let text):
                guard context == .text, typesUnboundText else {
                    return .passthrough
                }
                return .intent(
                    .edit(.insert(text))
                )

            case .pointer(let pointer):
                guard let effect = effect(for: .pointer(pointer.kind), in: context) else {
                    return .passthrough
                }
                return interpretation(
                    of: effect,
                    at: pointer.position
                )
            }
        }

        /// A spoken phrase, from a speech recognizer or a voice command line.
        public func interpret(
            phrase: String,
            in context: SurfaceContext
        ) -> SurfaceInterpretation {
            guard !disabledDevices.contains(.voice),
                  let effect = effect(for: .phrase(Self.normalized(phrase)), in: context)
            else {
                return .passthrough
            }
            return interpretation(
                of: effect,
                at: nil
            )
        }

        public mutating func reset() {}

        private func effect(
            for trigger: Trigger,
            in context: SurfaceContext
        ) -> Effect? {
            let trigger = Self.normalized(trigger)
            return entries.last { entry in
                Self.normalized(entry.trigger) == trigger
                    && entry.applies(in: context)
                    && isEnabled(entry)
            }?.effect
        }

        private func interpretation(
            of effect: Effect,
            at position: SurfaceInput.Pointer.Position?
        ) -> SurfaceInterpretation {
            switch effect {
            case .intent(let intent):
                return .intent(intent)

            case .pickUnderPointer:
                guard let position,
                      let identifier = hits.identifier(at: position)
                else {
                    return .consumed
                }
                return .intent(
                    .pick(identifier)
                )
            }
        }

        private static func typedText(
            _ key: SurfaceInput.Key
        ) -> String? {
            switch key {
            case .char(let text):
                return text

            case .space:
                return " "

            default:
                return nil
            }
        }

        private static func normalized(
            _ trigger: Trigger
        ) -> Trigger {
            if case .phrase(let phrase) = trigger {
                return .phrase(normalized(phrase))
            }
            return trigger
        }

        private static func normalized(
            _ phrase: String
        ) -> String {
            let characters = Substring(phrase)
                .drop { $0.isWhitespace }
                .reversed()
                .drop { $0.isWhitespace }
                .reversed()
            return String(characters).lowercased()
        }
    }
}
