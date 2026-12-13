import SwiftUI

/// A list section header in `secondaryText` instead of the system gray,
/// which the accessibility audit found just short of WCAG contrast.
package struct SectionHeading: View {
    private let text: Text

    package init(_ text: Text) {
        self.text = text
    }

    package var body: some View {
        text.foregroundStyle(.secondaryText)
    }
}

extension Section where Parent == SectionHeading, Footer == EmptyView, Content: View {
    /// `Section(heading: "About") { … }`: the same as `Section("About")`,
    /// with a header that meets contrast.
    @MainActor
    package init(heading: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { SectionHeading(Text(heading)) })
    }

    /// For headings that are already localized strings, like `MediaKind.creatorsHeading`.
    @_disfavoredOverload
    @MainActor
    package init(heading: some StringProtocol, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { SectionHeading(Text(heading)) })
    }
}

/// A section footer in `secondaryText`, for the same reason as `SectionHeading`.
package struct SectionFooter<Content: View>: View {
    private let content: Content

    package init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    package var body: some View {
        content.foregroundStyle(.secondaryText)
    }
}
