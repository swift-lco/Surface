import Surface
import Testing

private enum Mode: Hashable, Sendable {
    case normal
    case insert
}

private enum Action: Sendable, Equatable {
    case showWork
}

enum BindingMapTests {
    static let suite = TestSuite("binding map") {
        Test("leader sequence resolves and pends between strokes") { _ in
            var map = SurfaceBinding.Map<Mode, Action>(timeout: .milliseconds(750))
            map.bind([.leader, .char("p"), .char("v")], to: .showWork, modes: [.normal])

            let one = map.handle(.space, mode: .normal, atNanoseconds: 0)
            let two = map.handle(.char("p"), mode: .normal, atNanoseconds: 200_000_000)
            let three = map.handle(.char("v"), mode: .normal, atNanoseconds: 500_000_000)

            try Expect.true(one.isPending && two.isPending, "pending prefix")
            try Expect.true(one.replay.isEmpty && two.replay.isEmpty, "nothing replayed")
            try Expect.equal(three.action, .showWork, "sequence resolved")
            try Expect.true(three.replay.isEmpty, "nothing replayed at the end")
        }

        Test("unmapped modes pass input through") { _ in
            var map = SurfaceBinding.Map<Mode, Action>()
            map.bind([.leader, .char("p")], to: .showWork, modes: [.normal])

            let insert = map.handle(.space, mode: .insert, atNanoseconds: 0)
            try Expect.isNil(insert.action, "no action in insert")
            try Expect.equal(insert.replay, [.space], "space replayed")
            try Expect.false(insert.isPending, "nothing pending")
        }

        Test("a mismatch replays every key in order") { _ in
            var map = SurfaceBinding.Map<Mode, Action>()
            map.bind([.leader, .char("p"), .char("v")], to: .showWork, modes: [.normal])

            _ = map.handle(.space, mode: .normal, atNanoseconds: 0)
            _ = map.handle(.char("p"), mode: .normal, atNanoseconds: 100)
            let invalid = map.handle(.char("x"), mode: .normal, atNanoseconds: 200)

            try Expect.equal(invalid.replay, [.space, .char("p"), .char("x")], "replayed")
            try Expect.isNil(invalid.action, "no action")
        }

        Test("timeouts replay the expired prefix") { _ in
            var map = SurfaceBinding.Map<Mode, Action>(timeout: .milliseconds(750))
            map.bind([.leader, .char("p"), .char("v")], to: .showWork, modes: [.normal])

            _ = map.handle(.space, mode: .normal, atNanoseconds: 1_000_000_000)
            let expired = map.handle(.char("p"), mode: .normal, atNanoseconds: 2_000_000_000)
            try Expect.equal(expired.replay, [.space, .char("p")], "expired on the next key")
            try Expect.false(expired.isPending, "nothing pending")

            _ = map.handle(.space, mode: .normal, atNanoseconds: 4_000_000_000)
            try Expect.equal(
                map.expire(atNanoseconds: 4_800_000_000),
                [.space],
                "expired on a tick"
            )
        }

        Test("escape cancels a pending prefix") { _ in
            var map = SurfaceBinding.Map<Mode, Action>()
            map.bind([.leader, .char("p")], to: .showWork, modes: [.normal])

            _ = map.handle(.space, mode: .normal, atNanoseconds: 0)
            let escaped = map.handle(.escape, mode: .normal, atNanoseconds: 100)
            try Expect.false(escaped.isPending, "cancelled")
            try Expect.true(escaped.replay.isEmpty, "nothing replayed")
            try Expect.isNil(escaped.action, "no action")
        }

        Test("the leader is configurable") { _ in
            var map = SurfaceBinding.Map<Mode, Action>(leader: .char(","), timeout: .milliseconds(600))
            map.bind([.leader, .char("p"), .char("v")], to: .showWork, modes: [.normal])

            _ = map.handle(.char(","), mode: .normal, atNanoseconds: 0)
            _ = map.handle(.char("p"), mode: .normal, atNanoseconds: 200_000_000)
            try Expect.equal(
                map.handle(.char("v"), mode: .normal, atNanoseconds: 500_000_000).action,
                .showWork,
                "comma leader"
            )
        }
    }
}
