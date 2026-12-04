import Foundation
import XCTest
@testable import MealRoutine

/// The kitchen rounding table. Stored values stay exact; only the reading changes.
final class KitchenQuantityTests: XCTestCase {
    private func cook(_ quantity: Double, _ unit: String) -> String {
        KitchenQuantity.format(quantity: quantity, unit: unit, purpose: .cooking)
    }

    private func shop(_ quantity: Double, _ unit: String) -> String {
        KitchenQuantity.format(quantity: quantity, unit: unit, purpose: .shopping)
    }

    func testCountsRoundToHalvesThenWholeNumbersAndNeverToZero() {
        let lemon = (0.5).squareRoot()
        XCTAssertEqual(cook(lemon, "piece"), "½ adet")
        XCTAssertEqual(shop(lemon, "piece"), "1 adet")
        XCTAssertEqual(cook(1.37, "piece"), "1½ adet")
        XCTAssertEqual(shop(1.37, "piece"), "1½ adet")
        XCTAssertEqual(cook(0.2, "adet"), "½ adet")
        XCTAssertEqual(cook(3, "piece"), "3 adet")
        XCTAssertEqual(cook(3.4, "piece"), "3 adet")
        XCTAssertEqual(cook(3.6, "piece"), "4 adet")
        XCTAssertEqual(shop(3.2, "piece"), "4 adet")
        XCTAssertEqual(cook(4.4, "piece"), "4 adet")
        XCTAssertEqual(shop(4.4, "piece"), "5 adet")
        XCTAssertEqual(cook(0, "piece"), "0 adet")
        XCTAssertEqual(cook(0.4, "clove"), "½ diş")
        XCTAssertEqual(cook(2.2, "diş"), "2 diş")
        XCTAssertEqual(cook(2.6, "slice"), "2½ dilim")
        XCTAssertEqual(shop(2.1, "sprig"), "2½ dal")
        XCTAssertEqual(cook(0.4, "pinch"), "1 tutam")
        XCTAssertEqual(cook(1.6, "tutam"), "2 tutam")
    }

    func testSpoonsRoundToHalvesAndSmallMillilitresBecomeSpoons() {
        XCTAssertEqual(cook((0.5).squareRoot(), "tsp"), "½ tatlı kaşığı")
        XCTAssertEqual(cook(1, "tsp"), "1 tatlı kaşığı")
        XCTAssertEqual(cook(0.2, "tbsp"), "½ yemek kaşığı")
        XCTAssertEqual(cook(1.2, "yemek kaşığı"), "1 yemek kaşığı")
        XCTAssertEqual(cook(1.3, "tbsp"), "1½ yemek kaşığı")
        XCTAssertEqual(shop(1.1, "tbsp"), "1½ yemek kaşığı")

        XCTAssertEqual(cook(13.5, "ml"), "1 yemek kaşığı")
        XCTAssertEqual(shop(13.5, "ml"), "1 yemek kaşığı")
        XCTAssertEqual(cook(5, "ml"), "1 çay kaşığı")
        XCTAssertEqual(cook(2, "ml"), "½ çay kaşığı")
        XCTAssertEqual(cook(1, "ml"), "¼ çay kaşığı")
        XCTAssertEqual(cook(7.5, "ml"), "½ yemek kaşığı")
        XCTAssertEqual(cook(10, "ml"), "1 tatlı kaşığı")
        XCTAssertEqual(cook(15, "ml"), "1 yemek kaşığı")
        XCTAssertEqual(cook(20, "ml"), "2 tatlı kaşığı")
        XCTAssertEqual(cook(30, "ml"), "2 yemek kaşığı")
        XCTAssertEqual(shop(16, "ml"), "2 tatlı kaşığı")
        XCTAssertEqual(cook(44, "ml"), "3 yemek kaşığı")
    }

    func testLargerVolumesUseStepsAndLitresKeepOneDecimal() {
        XCTAssertEqual(cook(45, "ml"), "45 ml")
        XCTAssertEqual(cook(46, "ml"), "45 ml")
        XCTAssertEqual(shop(46, "ml"), "50 ml")
        XCTAssertEqual(cook(230, "ml"), "230 ml")
        XCTAssertEqual(shop(231, "ml"), "240 ml")
        XCTAssertEqual(cook(260, "ml"), "250 ml")
        XCTAssertEqual(cook(640, "ml"), "650 ml")
        XCTAssertEqual(shop(610, "ml"), "650 ml")
        XCTAssertEqual(cook(1_000, "ml"), "1 l")
        XCTAssertEqual(cook(1_250, "ml"), "1,3 l")
        XCTAssertEqual(shop(1_010, "ml"), "1,1 l")
        XCTAssertEqual(cook(1.5, "l"), "1½ l")
        XCTAssertFalse(cook(1_000, "ml").contains(",0"))
    }

    func testGramsUseStepsAndKilogramsKeepOneDecimal() {
        XCTAssertEqual(cook(1, "g"), "5 g")
        XCTAssertEqual(shop(1, "g"), "5 g")
        XCTAssertEqual(cook(12, "g"), "10 g")
        XCTAssertEqual(shop(12, "g"), "15 g")
        XCTAssertEqual(cook(50, "g"), "50 g")
        XCTAssertEqual(cook(51, "g"), "50 g")
        XCTAssertEqual(shop(51, "g"), "60 g")
        XCTAssertEqual(cook(230, "g"), "230 g")
        XCTAssertEqual(cook(260, "g"), "250 g")
        XCTAssertEqual(shop(260, "g"), "275 g")
        XCTAssertEqual(cook(640, "g"), "650 g")
        XCTAssertEqual(cook(1_000, "g"), "1 kg")
        XCTAssertEqual(cook(1_125, "g"), "1,1 kg")
        XCTAssertEqual(cook(1.125, "kg"), "1,1 kg")
        XCTAssertEqual(cook(1.5, "kg"), "1½ kg")
        XCTAssertEqual(shop(1.11, "kg"), "1,2 kg")
        XCTAssertEqual(cook(0.05, "kg"), "50 g")
        XCTAssertEqual(cook(0.6, "kg"), "600 g")
        XCTAssertFalse(cook(1_500, "g").contains("00"))
    }

    func testCupsRoundToQuarters() {
        XCTAssertEqual(cook(1.3, "cup"), "1¼ su bardağı")
        XCTAssertEqual(cook(1.3, "su bardağı"), "1¼ su bardağı")
        XCTAssertEqual(shop(1.1, "bardak"), "1¼ su bardağı")
        XCTAssertEqual(cook(2, "su bardağı"), "2 su bardağı")
        XCTAssertEqual(cook(0.2, "cup"), "¼ su bardağı")
    }

    func testTasteAndMissingAmountsStayWords() {
        XCTAssertEqual(KitchenQuantity.format(quantity: nil, unit: "toTaste", purpose: .cooking), "damak tadına")
        XCTAssertEqual(KitchenQuantity.format(quantity: 1, unit: "damak tadına", purpose: .shopping), "damak tadına")
        XCTAssertEqual(KitchenQuantity.format(quantity: nil, unit: "piece", purpose: .cooking), "adet")
    }

    func testStoredFormattingStillPrintsTheExactDecimals() {
        let raw = QuantityFormat.quantityAndUnit(quantity: (0.5).squareRoot(), unit: "piece")
        XCTAssertTrue(raw.contains("71"), raw)
        XCTAssertNotEqual(raw, cook((0.5).squareRoot(), "piece"))
    }
}
