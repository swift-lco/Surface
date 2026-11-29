public extension SurfaceTextInput {
    enum Event:
        Sendable,
        Codable,
        Hashable
    {
        case changed
        case submitRequested
        case cancelRequested
    }

    struct State:
        Sendable,
        Codable,
        Hashable
    {
        public private(set) var text: String
        public private(set) var cursorOffset: Int

        public init(
            text: String = "",
            cursorOffset: Int? = nil
        ) {
            self.text = text
            self.cursorOffset = min(
                max(
                    0,
                    cursorOffset ?? text.count
                ),
                text.count
            )
        }

        public var isEmpty: Bool {
            text.isEmpty
        }

        public var isAtStart: Bool {
            cursorOffset == 0
        }

        public var isAtEnd: Bool {
            cursorOffset == text.count
        }

        public mutating func handle(
            _ key: SurfaceInput.Key
        ) -> Event? {
            switch key {
            case .char(let value):
                return insert(
                    value
                )
                    ? .changed
                    : nil

            case .space:
                _ = insert(
                    " "
                )
                return .changed

            case .backspace,
                 .control("H"):
                return deleteBackward()
                    ? .changed
                    : nil

            case .delete:
                return deleteForward()
                    ? .changed
                    : nil

            case .left,
                 .control("B"):
                return moveLeft()
                    ? .changed
                    : nil

            case .right,
                 .control("F"):
                return moveRight()
                    ? .changed
                    : nil

            case .home,
                 .control("A"):
                return moveToStart()
                    ? .changed
                    : nil

            case .end,
                 .control("E"):
                return moveToEnd()
                    ? .changed
                    : nil

            case .enter:
                return .submitRequested

            case .escape:
                return .cancelRequested

            default:
                return nil
            }
        }

        public mutating func replace(
            with text: String,
            cursorOffset: Int? = nil
        ) {
            self.text = text
            self.cursorOffset = min(
                max(
                    0,
                    cursorOffset ?? text.count
                ),
                text.count
            )
        }

        @discardableResult
        public mutating func insert(
            _ value: String
        ) -> Bool {
            guard !value.isEmpty else {
                return false
            }

            let insertionIndex = index(
                at: cursorOffset
            )

            text.insert(
                contentsOf: value,
                at: insertionIndex
            )

            cursorOffset += value.count
            return true
        }

        @discardableResult
        public mutating func deleteBackward() -> Bool {
            guard cursorOffset > 0 else {
                return false
            }

            let start = index(
                at: cursorOffset - 1
            )
            let end = index(
                at: cursorOffset
            )

            text.removeSubrange(
                start..<end
            )

            cursorOffset -= 1
            return true
        }

        @discardableResult
        public mutating func deleteForward() -> Bool {
            guard cursorOffset < text.count else {
                return false
            }

            let start = index(
                at: cursorOffset
            )
            let end = index(
                at: cursorOffset + 1
            )

            text.removeSubrange(
                start..<end
            )

            return true
        }

        @discardableResult
        public mutating func moveLeft(
            by amount: Int = 1
        ) -> Bool {
            let previous = cursorOffset

            cursorOffset = max(
                0,
                cursorOffset - max(
                    1,
                    amount
                )
            )

            return cursorOffset != previous
        }

        @discardableResult
        public mutating func moveRight(
            by amount: Int = 1
        ) -> Bool {
            let previous = cursorOffset

            cursorOffset = min(
                text.count,
                cursorOffset + max(
                    1,
                    amount
                )
            )

            return cursorOffset != previous
        }

        @discardableResult
        public mutating func moveToStart() -> Bool {
            let previous = cursorOffset
            cursorOffset = 0
            return cursorOffset != previous
        }

        @discardableResult
        public mutating func moveToEnd() -> Bool {
            let previous = cursorOffset
            cursorOffset = text.count
            return cursorOffset != previous
        }

        public mutating func clear() {
            text = ""
            cursorOffset = 0
        }

        /// Applies one edit; `true` when the text or the caret moved.
        @discardableResult
        public mutating func apply(
            _ edit: SurfaceIntent.TextEdit
        ) -> Bool {
            switch edit {
            case .insert(let value):
                return insert(
                    value
                )

            case .deleteBackward:
                return deleteBackward()

            case .deleteForward:
                return deleteForward()

            case .moveLeft:
                return moveLeft()

            case .moveRight:
                return moveRight()

            case .moveToStart:
                return moveToStart()

            case .moveToEnd:
                return moveToEnd()

            case .moveWordForward:
                return move(to: nextWordStart())

            case .moveWordBackward:
                return move(to: previousWordStart())

            case .deleteToEnd:
                return delete(upTo: text.count)

            case .deleteWordForward:
                return delete(upTo: nextWordStart())

            case .replace(let value):
                let changed = value != text || cursorOffset != value.count
                replace(
                    with: value
                )
                return changed

            case .clear:
                let changed = !text.isEmpty
                clear()
                return changed
            }
        }

        /// The offset of the next word's first character, or the end.
        public func nextWordStart() -> Int {
            let characters = Array(text)
            var offset = cursorOffset
            while offset < characters.count, !characters[offset].isWhitespace {
                offset += 1
            }
            while offset < characters.count, characters[offset].isWhitespace {
                offset += 1
            }
            return offset
        }

        /// The offset of this word's first character when inside it past the
        /// start, else the previous word's.
        public func previousWordStart() -> Int {
            let characters = Array(text)
            var offset = cursorOffset
            while offset > 0, characters[offset - 1].isWhitespace {
                offset -= 1
            }
            while offset > 0, !characters[offset - 1].isWhitespace {
                offset -= 1
            }
            return offset
        }

        private mutating func move(
            to offset: Int
        ) -> Bool {
            let target = min(max(0, offset), text.count)
            guard target != cursorOffset else {
                return false
            }
            cursorOffset = target
            return true
        }

        /// Deletes from the caret up to `end`; the caret stays.
        private mutating func delete(
            upTo end: Int
        ) -> Bool {
            let end = min(max(cursorOffset, end), text.count)
            guard end > cursorOffset else {
                return false
            }
            text.removeSubrange(index(at: cursorOffset)..<index(at: end))
            return true
        }

        private func index(
            at offset: Int
        ) -> String.Index {
            text.index(
                text.startIndex,
                offsetBy: min(
                    max(
                        0,
                        offset
                    ),
                    text.count
                )
            )
        }
    }
}
