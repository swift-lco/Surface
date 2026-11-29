/// How strongly something asks for attention. With `SurfaceRole`, the only
/// visual vocabulary in the core; each projection picks its own styles.
public enum SurfaceTone:
    String,
    Sendable,
    Codable,
    Hashable,
    CaseIterable
{
    case neutral
    case active
    case success
    case warning
    case failure
}

/// What an action does, for its placement and its guard: the primary action is
/// the default, cancel answers a dismissal, a destructive one is never the
/// default.
public enum SurfaceRole:
    String,
    Sendable,
    Codable,
    Hashable,
    CaseIterable
{
    case primary
    case secondary
    case destructive
    case cancel
}
