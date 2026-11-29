#if canImport(SwiftUI)
import Surface
import SwiftUI

/// A `SurfaceContent` as SwiftUI: prose wraps, preformatted text and code keep
/// a fixed-width face, a diff colours its added and removed lines.
public struct SurfaceContentView: View {
    public let content: SurfaceContent

    public init(
        _ content: SurfaceContent
    ) {
        self.content = content
    }

    public var body: some View {
        switch content.format {
        case .prose:
            Text(content.text)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

        case .preformatted, .code:
            ScrollView(.horizontal) {
                Text(content.text)
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
            }

        case .diff:
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(content.lines.enumerated()), id: \.offset) { _, line in
                        Text(String(line))
                            .font(.body.monospaced())
                            .foregroundStyle(Self.colour(of: line))
                    }
                }
                .textSelection(.enabled)
                .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private static func colour(
        of line: Substring
    ) -> Color {
        if line.hasPrefix("@@") { return .secondary }
        if line.hasPrefix("+") { return .green }
        if line.hasPrefix("-") { return .red }
        return .primary
    }
}
#endif
