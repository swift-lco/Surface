#if canImport(SwiftUI)
import Surface
import SwiftUI

/// A card as SwiftUI: its title in the tone's colour, the summary, content the
/// caller supplies (documents drawn its own way), and the actions as buttons
/// with their roles. A destructive action is never the default.
public struct SurfaceCardView<Content: View>: View {
    public let card: SurfaceElement.Card
    public let onAction: (SurfaceIdentifier) -> Void
    private let content: Content

    public init(
        _ card: SurfaceElement.Card,
        onAction: @escaping (SurfaceIdentifier) -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.card = card
        self.onAction = onAction
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(card.title)
                .font(.headline)
                .foregroundStyle(Self.colour(card.tone))
            if let summary = card.summary {
                Text(summary).textSelection(.enabled)
            }
            content
            if let actions = card.actions {
                HStack {
                    ForEach(actions.actions) { action in
                        button(action)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func button(
        _ action: SurfaceElement.Action
    ) -> some View {
        let button = Button(action.title, role: Self.role(action.role)) {
            onAction(action.id)
        }
        .disabled(!action.isEnabled)
        .help(action.detail ?? "")
        if action.role == .primary {
            button.buttonStyle(.borderedProminent)
        } else {
            button
        }
    }

    private static func role(
        _ role: SurfaceRole
    ) -> ButtonRole? {
        switch role {
        case .destructive: .destructive
        case .cancel: .cancel
        case .primary, .secondary: nil
        }
    }

    private static func colour(
        _ tone: SurfaceTone
    ) -> Color {
        switch tone {
        case .neutral: .primary
        case .active: .accentColor
        case .success: .green
        case .warning: .orange
        case .failure: .red
        }
    }
}

public extension SurfaceCardView where Content == EmptyView {
    init(
        _ card: SurfaceElement.Card,
        onAction: @escaping (SurfaceIdentifier) -> Void
    ) {
        self.init(card, onAction: onAction) { EmptyView() }
    }
}
#endif
