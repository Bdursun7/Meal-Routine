import Foundation

/// Credits for bundled recipes. Catalog dinners are MealRoutine originals.
enum Attribution {
    static let mealRoutine = "Tarif: MealRoutine (özgün metin)"

    /// Detail credit. Bundled MealRoutine rows show `mealRoutine`. Imported or
    /// manual rows show their own attribution. An empty provider no longer
    /// falls back to a UniTools line.
    static func recipeLine(provider: String, attribution: String) -> String {
        let key = provider.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let line = attribution.trimmingCharacters(in: .whitespacesAndNewlines)
        if key == "import" || key == "manual" || key == "saved" || key == "external" {
            return line.isEmpty ? "Kaynak: dış tarif" : line
        }
        if line.isEmpty || key == "unitools" || key.isEmpty {
            return mealRoutine
        }
        return line
    }
}
