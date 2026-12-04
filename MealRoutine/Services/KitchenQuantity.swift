import Foundation

/// How a scaled quantity is shown. The stored number stays exact.
///
/// Cooking (recipe detail, cooking mode, Evdekiler deduction copy) rounds to
/// the nearest kitchen step. Shopping (Market totals and “still to buy”) rounds
/// up, so the list never asks for less than the recipe needs.
enum KitchenQuantityPurpose: Equatable, Sendable {
    case cooking
    case shopping
}

/// Presentation rounding for scaled recipe amounts.
///
/// `PortionScaler` and `GroceryMerger` keep the exact figure. This type only
/// builds the string a person reads. Editors keep using `QuantityFormat.string`,
/// which round-trips the stored value.
///
/// Spoon volumes, used only when millilitres are rewritten as spoons:
/// - çay kaşığı = 5 ml, nearest ¼
/// - tatlı kaşığı = 10 ml, nearest ½
/// - yemek kaşığı = 15 ml, nearest ½
///
/// Catalog `tsp` is already labeled “tatlı kaşığı” and `tbsp` “yemek kaşığı”.
/// Those stay in their own unit; only a millilitre amount is converted.
/// Amounts under 45 ml become spoons. From 10 ml up, çay kaşığı is not used,
/// so 13,5 ml becomes “1 yemek kaşığı” rather than a pile of teaspoons.
/// Ties pick a whole spoon, then the larger spoon.
///
/// Larger volumes: 45–<100 ml by 5, 100–<250 by 10, 250–<500 by 25,
/// 500–<1000 by 50, and 1000 ml and above as litres with one decimal.
///
/// Grams: ≤50 by 5, ≤250 by 10, ≤500 by 25, <1000 by 50.
/// 1000 g and above is kilograms with one decimal. A stored kilogram under
/// that line is shown in grams (0,05 kg → 50 g).
///
/// Counts (`adet`, `diş`, `dilim`, `dal`): nearest ½ up to 3, whole numbers
/// above that. `tutam` is always a whole number. A positive amount never
/// displays as 0; the smallest step is the floor.
///
/// `su bardağı` / cup: nearest ¼.
enum KitchenQuantity {
    static func format(quantity: Double?, unit: String, purpose: KitchenQuantityPurpose) -> String {
        let code = UnitNormalization.parse(unit).code
        if code == "toTaste" || quantity == nil {
            return UnitLabels.turkish(code)
        }
        guard let quantity, quantity.isFinite, quantity > 0 else {
            return "0 \(UnitLabels.turkish(code))"
        }
        if isCup(unit) {
            let rounded = apply(quantity, step: 0.25, purpose: purpose)
            return "\(number(rounded)) su bardağı"
        }
        switch code {
        case "g":
            return mass(grams: quantity, purpose: purpose)
        case "kg":
            return mass(grams: quantity * 1_000, purpose: purpose)
        case "ml":
            return volume(millilitres: quantity, purpose: purpose)
        case "l":
            return volume(millilitres: quantity * 1_000, purpose: purpose)
        case "tbsp":
            return spoonCount(quantity, step: 0.5, label: UnitLabels.turkish("tbsp"), purpose: purpose)
        case "tsp":
            return spoonCount(quantity, step: 0.5, label: UnitLabels.turkish("tsp"), purpose: purpose)
        case "piece", "clove", "slice", "sprig":
            let step = quantity <= 3 ? 0.5 : 1
            return "\(number(apply(quantity, step: step, purpose: purpose))) \(UnitLabels.turkish(code))"
        case "pinch":
            return "\(number(apply(quantity, step: 1, purpose: purpose))) \(UnitLabels.turkish(code))"
        default:
            let step = quantity <= 3 ? 0.5 : 1
            let label = UnitLabels.turkish(code)
            return "\(number(apply(quantity, step: step, purpose: purpose))) \(label)"
        }
    }

    // MARK: - Mass and volume

    private static func mass(grams: Double, purpose: KitchenQuantityPurpose) -> String {
        if grams >= 1_000 {
            return "\(number(apply(grams / 1_000, step: 0.1, purpose: purpose))) kg"
        }
        let step: Double
        if grams <= 50 {
            step = 5
        } else if grams <= 250 {
            step = 10
        } else if grams <= 500 {
            step = 25
        } else {
            step = 50
        }
        let rounded = apply(grams, step: step, purpose: purpose)
        if rounded >= 1_000 {
            return "\(number(apply(rounded / 1_000, step: 0.1, purpose: purpose))) kg"
        }
        return "\(number(rounded)) g"
    }

    private static func volume(millilitres: Double, purpose: KitchenQuantityPurpose) -> String {
        if millilitres < 45, let spoons = spoons(for: millilitres, purpose: purpose) {
            return spoons
        }
        if millilitres >= 1_000 {
            return "\(number(apply(millilitres / 1_000, step: 0.1, purpose: purpose))) l"
        }
        let step: Double
        if millilitres < 100 {
            step = 5
        } else if millilitres < 250 {
            step = 10
        } else if millilitres < 500 {
            step = 25
        } else {
            step = 50
        }
        let rounded = apply(millilitres, step: step, purpose: purpose)
        if rounded >= 1_000 {
            return "\(number(apply(rounded / 1_000, step: 0.1, purpose: purpose))) l"
        }
        return "\(number(rounded)) ml"
    }

    /// One spoon a millilitre amount can be rewritten as.
    private struct Spoon {
        var label: String
        var millilitres: Double
        var step: Double
    }

    private static let tablespoon = Spoon(label: "yemek kaşığı", millilitres: 15, step: 0.5)
    private static let dessertspoon = Spoon(label: "tatlı kaşığı", millilitres: 10, step: 0.5)
    private static let teaspoon = Spoon(label: "çay kaşığı", millilitres: 5, step: 0.25)

    private struct SpoonChoice {
        var text: String
        var error: Double
        var whole: Bool
        var millilitres: Double
    }

    private static func spoons(for millilitres: Double, purpose: KitchenQuantityPurpose) -> String? {
        var options = [tablespoon, dessertspoon]
        if millilitres < 10 {
            options.append(teaspoon)
        }
        var best: SpoonChoice?
        for spoon in options {
            let count = apply(millilitres / spoon.millilitres, step: spoon.step, purpose: purpose)
            let shown = count * spoon.millilitres
            let choice = SpoonChoice(
                text: "\(number(count)) \(spoon.label)",
                error: abs(shown - millilitres),
                whole: abs(count - count.rounded()) < 0.000_001,
                millilitres: spoon.millilitres
            )
            if let current = best {
                if prefers(choice, over: current) { best = choice }
            } else {
                best = choice
            }
        }
        return best?.text
    }

    /// Smaller error wins. An equal error prefers a whole spoon, then the larger spoon.
    private static func prefers(_ candidate: SpoonChoice, over current: SpoonChoice) -> Bool {
        if candidate.error < current.error - 0.000_001 { return true }
        if candidate.error > current.error + 0.000_001 { return false }
        if candidate.whole != current.whole { return candidate.whole }
        return candidate.millilitres > current.millilitres
    }

    private static func spoonCount(
        _ quantity: Double,
        step: Double,
        label: String,
        purpose: KitchenQuantityPurpose
    ) -> String {
        "\(number(apply(quantity, step: step, purpose: purpose))) \(label)"
    }

    // MARK: - Steps and digits

    /// Nearest step, or the next step up. A positive value never collapses to 0.
    private static func apply(_ value: Double, step: Double, purpose: KitchenQuantityPurpose) -> Double {
        guard value > 0, step > 0, value.isFinite else { return 0 }
        let units = value / step
        let nearest = units.rounded()
        let chosen: Double
        if purpose == .shopping, abs(units - nearest) >= 0.000_001 {
            chosen = units.rounded(.up)
        } else {
            chosen = nearest
        }
        let result = chosen * step
        let cleaned = (max(result, step) * 10_000).rounded() / 10_000
        return cleaned
    }

    /// Whole numbers and unicode quarters. Anything else uses the Turkish decimal comma.
    private static func number(_ value: Double) -> String {
        let quarters = (value * 4).rounded()
        if abs(value * 4 - quarters) < 0.000_001 {
            let count = Int(quarters)
            let whole = count / 4
            let fraction = count % 4
            let glyphs = ["", "\u{00BC}", "\u{00BD}", "\u{00BE}"]
            if whole == 0 { return fraction == 0 ? "0" : glyphs[fraction] }
            if fraction == 0 { return String(whole) }
            return "\(whole)\(glyphs[fraction])"
        }
        return QuantityFormat.string(value)
    }

    private static func isCup(_ raw: String) -> Bool {
        let folded = UnitNormalization.fold(raw)
        return folded == "cup" || folded == "cups" || folded == "bardak" || folded == "subardagi" || folded == "subardak"
    }
}
