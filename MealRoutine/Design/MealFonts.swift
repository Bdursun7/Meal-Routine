import SwiftUI
import UIKit

/// Bundled Fraunces, Plus Jakarta Sans, and JetBrains Mono.
///
/// PostScript names were read from the static instances (name ID 6) with fontTools
/// and checked again with `fc-scan`. Fraunces is cut from the official variable font
/// at optical size 36, SOFT 0, WONK 1 — the mobile display/headline range.
/// If a face is not registered (previews, tests, a missing bundle), helpers return a
/// system font of the same design so SwiftUI never asks for a missing name.
enum MealFont {
    static let frauncesRegular = "Fraunces-Regular"
    static let frauncesSemibold = "Fraunces-SemiBold"
    static let frauncesBold = "Fraunces-Bold"

    static let jakartaRegular = "PlusJakartaSans-Regular"
    static let jakartaMedium = "PlusJakartaSans-Medium"
    static let jakartaSemibold = "PlusJakartaSans-SemiBold"
    static let jakartaBold = "PlusJakartaSans-Bold"

    static let monoRegular = "JetBrainsMono-Regular"
    static let monoMedium = "JetBrainsMono-Medium"

    static let bundledFileNames = [
        "Fraunces-Regular.ttf",
        "Fraunces-SemiBold.ttf",
        "Fraunces-Bold.ttf",
        "PlusJakartaSans-Regular.ttf",
        "PlusJakartaSans-Medium.ttf",
        "PlusJakartaSans-SemiBold.ttf",
        "PlusJakartaSans-Bold.ttf",
        "JetBrainsMono-Regular.ttf",
        "JetBrainsMono-Medium.ttf"
    ]

    static func display(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight) -> Font {
        custom(
            frauncesName(for: weight),
            size: size,
            relativeTo: style,
            weight: weight,
            design: .serif
        )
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

    static func mono(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight) -> Font {
        custom(
            monoName(for: weight),
            size: size,
            relativeTo: style,
            weight: weight,
            design: .monospaced
        )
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

    private static func frauncesName(for weight: Font.Weight) -> String {
        switch rank(weight) {
        case 7...: return frauncesBold
        case 6: return frauncesSemibold
        default: return frauncesRegular
        }
    }

    private static func jakartaName(for weight: Font.Weight) -> String {
        switch rank(weight) {
        case 7...: return jakartaBold
        case 6: return jakartaSemibold
        case 5: return jakartaMedium
        default: return jakartaRegular
        }
    }

    private static func monoName(for weight: Font.Weight) -> String {
        if rank(weight) >= 5 { return monoMedium }
        return monoRegular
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
