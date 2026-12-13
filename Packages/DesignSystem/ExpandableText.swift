import Core
import SwiftUI

/// Long text that starts collapsed with a "Show More" toggle.
///
/// Book descriptions and author bios can run to several screens. The toggle
/// only appears past a length threshold: measuring whether SwiftUI actually
/// truncated the text is possible but fiddly, and a rough cutoff is enough here.
package struct ExpandableText: View {
    private let text: String
    private let collapsedLineLimit: Int
    @State private var isExpanded = false
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Roughly how many characters fit on one line of a list row at the
    /// default text size. The toggle appears once the text could overflow
    /// the collapsed line limit (6 lines ≈ 270 characters).
    private static let charactersPerLine = 45

    package init(_ text: String, collapsedLineLimit: Int = 6) {
        self.text = text
        self.collapsedLineLimit = collapsedLineLimit
    }

    private var toggleThreshold: Int {
        let threshold = collapsedLineLimit * Self.charactersPerLine
        return typeSize.isAccessibilitySize ? threshold / 4 : threshold
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text)
                .lineLimit(isExpanded ? nil : collapsedLineLimit)

            // At accessibility sizes far fewer characters fill the line limit,
            // so offer the toggle much sooner rather than cut text off with no way to expand.
            if text.count > toggleThreshold {
                Button(isExpanded ? "Show Less" : "Show More") {
                    withAnimation { isExpanded.toggle() }
                }
                // Without this, tapping anywhere in the List row hits the button.
                .buttonStyle(.borderless)
            }
        }
    }
}

#Preview {
    List {
        ExpandableText(String(repeating: "A desert planet, a noble family, a prophecy. ", count: 20))
        ExpandableText("Short text has no toggle.")
    }
}
