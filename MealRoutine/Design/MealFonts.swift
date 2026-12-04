import SwiftUI
import UIKit

/// Bundled Plus Jakarta Sans.
///
/// PostScript names were read from the static instances (name ID 6).
/// If a face is not registered (previews, tests, a missing bundle), helpers return a
/// system font so SwiftUI never asks for a missing name.
enum MealFont {
    static let jakartaRegular = "PlusJakartaSans-Regular"
    static let jakartaMedium = "PlusJakartaSans-Medium"
    static let jakartaSemibold = "PlusJakartaSans-SemiBold"
    static let jakartaBold = "PlusJakartaSans-Bold"

    static let bundledFileNames = [
        "PlusJakartaSans-Regular.ttf",
        "PlusJakartaSans-Medium.ttf",
        "PlusJakartaSans-SemiBold.ttf",
        "PlusJakartaSans-Bold.ttf"
    ]

    /// Headings use Plus Jakarta Sans, the same family as body text.
    static func display(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight) -> Font {
        sans(size: size, relativeTo: style, weight: weight)
    }

    static func sans(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight) -> Font {
        custom(
            jakartaName(for: weight),
            size: size,
            relativeTo: style,
            weight: weight,
            design: .default
        )
    }

    /// Counts and clocks use Plus Jakarta Sans as well. One family across the app.
    static func mono(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight) -> Font {
        sans(size: size, relativeTo: style, weight: weight)
    }

    /// A system text style, drawn in Plus Jakarta Sans so Dynamic Type still applies.
    static func text(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        let (size, fallback) = metrics(style)
        return sans(size: size, relativeTo: style, weight: weight ?? fallback)
    }

    private static func metrics(_ style: Font.TextStyle) -> (CGFloat, Font.Weight) {
        if style == .largeTitle { return (34, .bold) }
        if style == .title { return (28, .regular) }
        if style == .title2 { return (22, .regular) }
        if style == .title3 { return (20, .regular) }
        if style == .headline { return (17, .semibold) }
        if style == .body { return (17, .regular) }
        if style == .callout { return (16, .regular) }
        if style == .subheadline { return (15, .regular) }
        if style == .footnote { return (13, .regular) }
        if style == .caption { return (12, .regular) }
        if style == .caption2 { return (11, .regular) }
        return (17, .regular)
    }

    static func isAvailable(_ postScriptName: String) -> Bool {
        UIFont(name: postScriptName, size: 12) != nil
    }

    private static func custom(
        _ postScriptName: String,
        size: CGFloat,
        relativeTo style: Font.TextStyle,
        weight: Font.Weight,
        design: Font.Design
    ) -> Font {
        if isAvailable(postScriptName) {
            return .custom(postScriptName, size: size, relativeTo: style)
        }
        return .system(style, design: design).weight(weight)
    }

    private static func jakartaName(for weight: Font.Weight) -> String {
        switch rank(weight) {
        case 7...: return jakartaBold
        case 6: return jakartaSemibold
        case 5: return jakartaMedium
        default: return jakartaRegular
        }
    }

    /// Ordered so a heavier requested weight still resolves when we only ship a few faces.
    private static func rank(_ weight: Font.Weight) -> Int {
        switch weight {
        case .ultraLight: 1
        case .thin: 2
        case .light: 3
        case .regular: 4
        case .medium: 5
        case .semibold: 6
        case .bold: 7
        case .heavy: 8
        case .black: 9
        default: 4
        }
    }
}
