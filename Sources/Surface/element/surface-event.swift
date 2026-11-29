/// What applying an intent did, for the interface to act on.
public enum SurfaceEvent:
    Sendable,
    Hashable
{
    /// State changed; draw again.
    case changed
    /// The question was answered; the answer is already validated and normalized.
    case answered(SurfaceAnswer)
    /// An optional question was declined.
    case skipped
    /// The element was dismissed without an answer.
    case dismissed
    /// The intent was refused, with the reason to show (too few selections, a
    /// required field left empty). State is unchanged apart from focus moving to
    /// what needs attention.
    case refused(SurfaceQuestion.Error)
    /// An item was activated: a tree leaf, a list entry, a button.
    case activated(SurfaceIdentifier)
    /// An item was toggled without being activated: a tree leaf, a list entry.
    case toggled(SurfaceIdentifier)
}
