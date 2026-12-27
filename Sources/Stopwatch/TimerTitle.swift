import SwiftUI

/// Let SwiftUI use the same type and line breaks for measuring and displaying the title.
struct TimerTitle: View {
    let name: String
    private static let padding: CGFloat = 7
    private static let maximum = 108 + 2 * padding

    private var normal: some View {
        Text(verbatim: name).font(.system(size: 23, weight: .medium))
    }

    private var full: some View {
        normal
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: TimerShape.titleWidth, alignment: .leading)
    }

    // Measure once when opening. Fitting names stay in the original 50-point header.
    func growth(available: CGFloat) -> CGFloat {
        let height = NSHostingView(rootView: full).fittingSize.height + 2 * Self.padding
        return max(0, min(available, min(height, Self.maximum) - TimerShape.headerHeight))
    }

    private var compact: some View {
        ViewThatFits(in: .horizontal) {
            normal.lineLimit(1).fixedSize()
            ViewThatFits(in: .vertical) {
                Text(verbatim: wrappingName)
                    .font(.system(size: 19, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: wrappingName)
                    .font(.system(size: 18, weight: .medium))
                    .lineLimit(2)
                    .truncationMode(.tail)
            }
        }
    }

    // Avoid a lone last word when wrapping an ordinary phrase.
    private var wrappingName: String {
        guard let space = name.lastIndex(of: " "), name[..<space].contains(" ") else {
            return name
        }
        var copy = name
        copy.replaceSubrange(space...space, with: "\u{00A0}")
        return copy
    }

    var body: some View {
        GeometryReader { area in
            Group {
                if area.size.height > TimerShape.headerHeight {
                    ViewThatFits(in: .vertical) {
                        full
                        ScrollView(.vertical) { full }
                            .scrollBounceBehavior(.basedOnSize)
                    }
                    .padding(.vertical, Self.padding)
                } else {
                    compact
                }
            }
            .frame(width: area.size.width, height: area.size.height, alignment: .leading)
        }
        .frame(width: TimerShape.titleWidth)
        // The action button or choices group already announces the entire name.
        .accessibilityHidden(true)
    }
}
