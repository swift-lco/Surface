import Surface
import Testing

private struct Entry: Sendable {
    var id: Int
    var enabled: Bool = true
}

private func list(
    _ count: Int,
    disabled: Set<Int> = [],
    current: Int? = nil
) -> SurfaceList.Control<Entry, Int> {
    SurfaceList.Control(
        items: (0..<count).map { Entry(id: $0, enabled: !disabled.contains($0)) },
        currentID: current,
        id: { $0.id },
        isEnabled: { $0.enabled }
    )
}

enum ListControlTests {
    static let suite = TestSuite("list control navigation") {
        Test("default key mapping") { _ in
            try Expect.equal(SurfaceIntent.Navigation(key: .char("j")), .vertical(1), "j")
            try Expect.equal(SurfaceIntent.Navigation(key: .up), .vertical(-1), "up")
            try Expect.equal(SurfaceIntent.Navigation(key: .char("h")), .horizontal(-1), "h")
            try Expect.equal(SurfaceIntent.Navigation(key: .home), .first, "home")
            try Expect.equal(SurfaceIntent.Navigation(key: .pageDown), .page(1), "page down")
            try Expect.isNil(SurfaceIntent.Navigation(key: .char("y")), "y is not navigation")
        }

        Test("list counts clamp and never wrap") { _ in
            var control = list(10)
            try Expect.equal(control.apply(.vertical(23), pageRows: 5), .currentChanged(9), "23j to last")
            try Expect.isNil(control.apply(.vertical(4), pageRows: 5), "at end stays")
            try Expect.equal(control.apply(.vertical(-3), pageRows: 5), .currentChanged(6), "3k")
            try Expect.equal(control.apply(.vertical(Int.min), pageRows: 5), .currentChanged(0), "huge k")
        }

        Test("a single step keeps the list's wrap mode") { _ in
            var control = list(3, current: 2)
            try Expect.equal(control.apply(.vertical(1), pageRows: 5), .currentChanged(0), "j wraps")
        }

        Test("list skips disabled items and counts only enabled ones") { _ in
            var control = list(6, disabled: [1, 2])
            try Expect.equal(control.apply(.vertical(2), pageRows: 5), .currentChanged(4), "2j over disabled")
            try Expect.equal(control.apply(.position(1), pageRows: 5), .currentChanged(3), "position lands on enabled")
            try Expect.equal(control.apply(.first, pageRows: 5), .currentChanged(0), "first")
            try Expect.equal(control.apply(.last, pageRows: 5), .currentChanged(5), "last")
        }

        Test("list pages use the page size") { _ in
            var control = list(50)
            try Expect.equal(control.apply(.halfPage(1), pageRows: 10), .currentChanged(5), "ctrl-d")
            try Expect.equal(control.apply(.page(2), pageRows: 10), .currentChanged(23), "2 ctrl-f")
            try Expect.isNil(control.apply(.horizontal(1), pageRows: 10), "horizontal ignored")
        }
    }
}
