public extension SurfaceBinding.Table {
    /// The default bindings, matching the terminal's current keys. Turn groups
    /// off per platform: a phone without `vim`, `emacs` or keyboard entries, a
    /// terminal without mouse reporting without `pointer`.
    static var standard: Self {
        var table = Self(
            name: "standard"
        )
        let items: Swift.Set<SurfaceContext> = [.items, .confirmation]
        let browsing: Swift.Set<SurfaceContext> = [.items, .confirmation, .document]

        // Movement.
        table.bind(.key(.up), to: .navigate(.vertical(-1)), in: browsing, group: .standard)
        table.bind(.key(.down), to: .navigate(.vertical(1)), in: browsing, group: .standard)
        table.bind(.key(.left), to: .navigate(.horizontal(-1)), in: browsing, group: .standard)
        table.bind(.key(.right), to: .navigate(.horizontal(1)), in: browsing, group: .standard)
        table.bind(.key(.home), to: .navigate(.first), in: browsing, group: .standard)
        table.bind(.key(.end), to: .navigate(.last), in: browsing, group: .standard)
        table.bind(.key(.pageUp), to: .navigate(.page(-1)), in: browsing, group: .standard)
        table.bind(.key(.pageDown), to: .navigate(.page(1)), in: browsing, group: .standard)
        table.bind(.key(.char("k")), to: .navigate(.vertical(-1)), in: browsing, group: .vim)
        table.bind(.key(.char("j")), to: .navigate(.vertical(1)), in: browsing, group: .vim)
        table.bind(.key(.char("h")), to: .navigate(.horizontal(-1)), in: browsing, group: .vim)
        table.bind(.key(.char("l")), to: .navigate(.horizontal(1)), in: browsing, group: .vim)
        table.bind(.key(.char("/")), to: .find, in: [.items], group: .vim)
        table.bind(.key(.control("P")), to: .navigate(.vertical(-1)), in: browsing, group: .emacs)
        table.bind(.key(.control("N")), to: .navigate(.vertical(1)), in: browsing, group: .emacs)

        // Acting.
        table.bind(.key(.space), to: .toggle, in: items, group: .standard)
        table.bind(.key(.controlSpace), to: .toggle, in: items, group: .standard)
        table.bind(.key(.enter), to: .activate, group: .standard)
        table.bind(.key(.enter, .control), to: .submit, group: .standard)
        table.bind(.key(.escape), to: .cancel, group: .standard)
        table.bind(.key(.control("C")), to: .cancel, group: .standard)
        table.bind(.key(.control("S")), to: .skip, in: [.items, .confirmation, .text], group: .standard)
        table.bind(.key(.tab), to: .focus(.next), group: .standard)
        table.bind(.key(.tab, .shift), to: .focus(.previous), group: .standard)
        table.bind(.key(.char("y")), to: .answer(.confirmation(true)), in: [.confirmation], group: .standard)
        table.bind(.key(.char("n")), to: .answer(.confirmation(false)), in: [.confirmation], group: .standard)

        // Text editing.
        table.bind(.key(.backspace), to: .edit(.deleteBackward), in: [.text], group: .editing)
        table.bind(.key(.control("H")), to: .edit(.deleteBackward), in: [.text], group: .editing)
        table.bind(.key(.delete), to: .edit(.deleteForward), in: [.text], group: .editing)
        table.bind(.key(.left), to: .edit(.moveLeft), in: [.text], group: .editing)
        table.bind(.key(.right), to: .edit(.moveRight), in: [.text], group: .editing)
        table.bind(.key(.home), to: .edit(.moveToStart), in: [.text], group: .editing)
        table.bind(.key(.end), to: .edit(.moveToEnd), in: [.text], group: .editing)
        table.bind(.key(.control("B")), to: .edit(.moveLeft), in: [.text], group: .emacs)
        table.bind(.key(.control("F")), to: .edit(.moveRight), in: [.text], group: .emacs)
        table.bind(.key(.control("A")), to: .edit(.moveToStart), in: [.text], group: .emacs)
        table.bind(.key(.control("E")), to: .edit(.moveToEnd), in: [.text], group: .emacs)
        // Includes or omits an optional form field.
        table.bind(.key(.control("O")), to: .toggle, in: [.text], group: .editing)

        // Pointer.
        table.bind(.pointer(.press), to: .pickUnderPointer, group: .pointer)
        table.bind(.pointer(.scrollUp), to: .intent(.navigate(.vertical(-3))), in: browsing, group: .pointer)
        table.bind(.pointer(.scrollDown), to: .intent(.navigate(.vertical(3))), in: browsing, group: .pointer)

        // Voice.
        for (phrase, intent) in [
            ("next", SurfaceIntent.navigate(.vertical(1))),
            ("down", .navigate(.vertical(1))),
            ("previous", .navigate(.vertical(-1))),
            ("up", .navigate(.vertical(-1))),
            ("first", .navigate(.first)),
            ("last", .navigate(.last)),
            ("select", .toggle),
            ("choose", .activate),
            ("open", .activate),
            ("submit", .submit),
            ("done", .submit),
            ("cancel", .cancel),
            ("skip", .skip),
        ] {
            table.bind(.phrase(phrase), to: intent, in: browsing, group: .voice)
        }
        table.bind(.phrase("yes"), to: .answer(.confirmation(true)), in: [.confirmation], group: .voice)
        table.bind(.phrase("no"), to: .answer(.confirmation(false)), in: [.confirmation], group: .voice)

        return table
    }
}
