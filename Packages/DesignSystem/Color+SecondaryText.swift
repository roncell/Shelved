import SwiftUI

extension ShapeStyle where Self == Color {
    /// Secondary text (years, captions, notes) that still meets WCAG AA
    /// contrast (4.5:1) on list backgrounds in light and dark mode.
    ///
    /// SwiftUI's `.secondary` is lighter than that: the accessibility audit
    /// flagged a year in `.secondary` as "contrast nearly passed". This keeps
    /// the visual hierarchy with darker grays: about 6:1 on white and 8:1 on
    /// the dark grouped background.
    package static var secondaryText: Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 0.70, alpha: 1)
                : UIColor(white: 0.36, alpha: 1)
        })
    }
}
