/// Turns elements into one target's interface: terminal frames, SwiftUI views,
/// HTML, plain text. A projection names the kinds it draws; everything else
/// reaches it already replaced by its fallback, so it never sees a kind it
/// cannot draw. Content and sections are always drawn.
public protocol SurfaceProjection {
    associatedtype Output

    /// The kinds drawn natively, besides content and sections.
    var supportedKinds: Swift.Set<SurfaceElement.Kind> { get }

    /// Draws an element the projection supports, with the session's state
    /// (cursors, answers, the selected tab) when there is one.
    func draw(
        _ element: SurfaceElement,
        session: SurfaceSession?
    ) -> Output
}

public extension SurfaceProjection {
    /// Resolves fallbacks for this projection, then draws.
    func project(
        _ element: SurfaceElement,
        session: SurfaceSession? = nil
    ) -> Output {
        draw(
            element.resolved(supporting: supportedKinds),
            session: session
        )
    }
}
