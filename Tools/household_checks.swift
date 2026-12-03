import Foundation

private func checkPlanKeys() {
    let dictionary = IngredientDictionary(entries: [
        IngredientEntry(id: "tomato", name: "Domates", synonyms: ["İri domates"], sourceIds: ["tomatoes"]),
        IngredientEntry(id: "cherry-tomato", name: "Cherry domates", sourceIds: []),
    ])
    let canonical = HouseholdGroceryKey.make(
        ingredientId: "tomatoes", unit: "adet", isManual: false, uuid: UUID(), dictionary: dictionary
    )
    if canonical != "tomato|piece" {
        fputs("FAIL plan sync key \(canonical)\n", stderr)
        exit(1)
    }
    if !HouseholdGroceryKey.samePlanIdentity("tomatoes|piece", "tomato|piece", dictionary: dictionary) {
        fputs("FAIL legacy tomatoes key should match tomato\n", stderr)
        exit(1)
    }
    if HouseholdGroceryKey.samePlanIdentity("cherry-tomato|piece", "tomato|piece", dictionary: dictionary) {
        fputs("FAIL cherry-tomato must stay separate\n", stderr)
        exit(1)
    }
    if HouseholdGroceryKey.samePlanIdentity("pantry-auto:tomato|unit:piece", "tomato|piece", dictionary: dictionary) {
        fputs("FAIL pantry shortfall must not match the plan key\n", stderr)
        exit(1)
    }
    let manual = UUID()
    if HouseholdGroceryKey.make(ingredientId: "tomato", unit: "piece", isManual: true, uuid: manual, dictionary: dictionary) != "manual:\(manual.uuidString)" {
        fputs("FAIL typed row keeps manual uuid key\n", stderr)
        exit(1)
    }
    let shortfall = "pantry-auto:tomato|unit:piece"
    if HouseholdGroceryKey.make(ingredientId: shortfall, unit: "piece", isManual: true, uuid: UUID(), dictionary: dictionary) != shortfall {
        fputs("FAIL shortfall check must keep the server key\n", stderr)
        exit(1)
    }
    if !HouseholdGroceryPreserve.survivesWeekRebuild(ingredientId: shortfall, isManual: true)
        || !HouseholdGroceryPreserve.survivesWeekRebuild(ingredientId: "pantry-cook:meal:tomato|unit:piece", isManual: false)
        || !HouseholdGroceryPreserve.survivesWeekRebuild(ingredientId: "manual:\(manual.uuidString)", isManual: true)
        || HouseholdGroceryPreserve.survivesWeekRebuild(ingredientId: "tomato", isManual: false) {
        fputs("FAIL week rebuild must keep extras and drop plan rows\n", stderr)
        exit(1)
    }
    let wireID = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
    let materialized = SharedGroceryMaterializer.rows(from: [
        SharedGroceryWire(id: wireID, itemKey: shortfall, quantity: 0.6, unit: "kg", lineSource: "shortfall", isChecked: true, revision: 2),
        SharedGroceryWire(id: wireID, itemKey: "tomato|piece", quantity: 2, unit: nil, lineSource: nil, isChecked: false, revision: 1),
    ], dictionary: dictionary)
    if materialized.count != 1 || materialized[0].quantity != 0.6 || materialized[0].unit != "kg" || materialized[0].isChecked != true || materialized[0].sourceRaw != "shortfall" {
        fputs("FAIL shared shortfall must materialize with decimal quantity\n", stderr)
        exit(1)
    }
}

private func checkCookingStepText() {
    let fifteen = StepDurationParser.durations(in: "15 dk dinlendirin")
    if fifteen.count != 1 || fifteen[0].seconds != 15 * 60 || fifteen[0].chipTitle != "15 dk" {
        fputs("FAIL 15 dk\n", stderr)
        exit(1)
    }
    let twenty = StepDurationParser.durations(in: "yaklaşık 20 dakika pişirin")
    if twenty.count != 1 || twenty[0].seconds != 20 * 60 || twenty[0].chipTitle != "20 dk" {
        fputs("FAIL 20 dakika\n", stderr)
        exit(1)
    }
    let hour = StepDurationParser.durations(in: "1 saat bekletin")
    if hour.count != 1 || hour[0].seconds != 3600 || hour[0].chipTitle != "1 saat" {
        fputs("FAIL 1 saat\n", stderr)
        exit(1)
    }
    let mixed = StepDurationParser.durations(in: "1 saat 15 dakika dinlendirin")
    if mixed.count != 1 || mixed[0].seconds != 75 * 60 || mixed[0].chipTitle != "1 sa 15 dk" {
        fputs("FAIL 1 saat 15 dakika -> \(mixed)\n", stderr)
        exit(1)
    }
    let half = StepDurationParser.durations(in: "1,5 saat mayalansın")
    if half.count != 1 || half[0].seconds != 5400 {
        fputs("FAIL 1,5 saat\n", stderr)
        exit(1)
    }
    let tight = StepDurationParser.durations(in: "1 dakika 30 saniye")
    if tight.count != 1 || tight[0].seconds != 90 || tight[0].chipTitle != "1 dk 30 sn" {
        fputs("FAIL 1 dakika 30 saniye -> \(tight)\n", stderr)
        exit(1)
    }
    let oven = StepDurationParser.durations(in: "230°C fırında salça ile kızartın")
    if !oven.isEmpty {
        fputs("FAIL oven text must not invent a timer -> \(oven)\n", stderr)
        exit(1)
    }
    let two = StepDurationParser.durations(in: "Önce 10 dk soteyin. Sonra 2 saat dinlendirin.")
    if two.count != 2 || two[0].seconds != 600 || two[1].seconds != 7200 {
        fputs("FAIL two separate durations -> \(two)\n", stderr)
        exit(1)
    }
    let quarter = StepDurationParser.durations(in: "yarım saat dinlendirin")
    if quarter.count != 1 || quarter[0].seconds != 1800 {
        fputs("FAIL yarım saat\n", stderr)
        exit(1)
    }

    let step = "Ilık suda mayayı eritip un ve tuzla yumuşak bir hamur yoğurun"
    let ingredients = [
        CookingIngredientMention(name: "Su", amount: "1 su bardağı"),
        CookingIngredientMention(name: "Un", amount: "2,5 su bardağı"),
        CookingIngredientMention(name: "Tuz", amount: "1 tatlı kaşığı"),
        CookingIngredientMention(name: "Dana kıyma", amount: "200 g"),
        CookingIngredientMention(name: "Kuru soğan & yeşil biber", amount: "2 adet"),
    ]
    let matched = CookingStepMentions.mentioned(in: step, ingredients: ingredients).map(\.name)
    if matched != ["Su", "Un", "Tuz"] {
        fputs("FAIL step ingredients -> \(matched)\n", stderr)
        exit(1)
    }
    let filling = "Kıyma, ince doğranmış soğan ve biberi harmanlayın"
    let fillingMatch = CookingStepMentions.mentioned(in: filling, ingredients: ingredients).map(\.name)
    if fillingMatch != ["Dana kıyma", "Kuru soğan & yeşil biber"] {
        fputs("FAIL filling ingredients -> \(fillingMatch)\n", stderr)
        exit(1)
    }
    if CookingStepMentions.mentions(name: "Un", in: "Hamuru yoğurun") {
        fputs("FAIL un must not match hamur\n", stderr)
        exit(1)
    }
}

@main
struct HouseholdChecks {
    static func main() {
        checkPlanKeys()
        checkCookingStepText()
        let failures = HouseholdLogicChecks.runAll()
        if failures.isEmpty {
            print("household checks passed")
        } else {
            for failure in failures {
                fputs("\(failure)\n", stderr)
            }
            exit(1)
        }
    }
}
