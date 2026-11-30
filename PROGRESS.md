# V5.2 Original Recipes — progress (batch 6 in progress)

Updated: 2026-11-30, 13:25 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b6`, stacked on `V5.2-Original-Recipes-b5` @ `0cddeb6`.
Batch 5 tip: `V5.2-Original-Recipes-b5` @ `0cddeb6`. Batch 4 tip: `V5.2-Original-Recipes-b4` @ `a8c5954`. Batch 3 tip: `V5.2-Original-Recipes-b3` @ `981b421`. Batch 2 tip: `V5.2-Original-Recipes-b2` @ `3bae643`. Batch 1 tip: `V5.2-Original-Recipes` @ `7af9dde`. Base: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 6 is the final set of remaining old 4-step MealRoutine originals in catalog order, starting at `ispanakli-gozleme` and ending at `cilbir` (25 recipes). **This tip: 10/25.** After this batch there should be no remaining old 4-step originals.

Split: 0 UniTools + 325 MealRoutine originals. `schemaVersion` stays 1.

## Texts rewritten this batch (10 / 25)

ispanakli-gozleme through cipura-izgara.

Next text slug: **`kalamar-tava`**. 15 remain (`kalamar-tava` through `cilbir`).

Existing `trDogfoodScore` / `hardIngredientPenalty` kept (`uskumru-dolma` hard=1). Gözleme keep skillet (one-pan). Pides and etli ekmek use “baked”, not “oven”. Izgara uskumru and çipura were renamed to drop “Grilled” and use “coals”.

## Photos this batch (10 / 25)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. Commons or empty photos on rewritten rows will be replaced with bundled AI photos.

## Remaining in batch 6 (15)

kalamar-tava, balik-koftesi, hamsili-ekmek, midye-tava, izgara-alabalik, pirinc-pilavi, sehriyeli-pilav, bulgur-pilavi, mercimekli-bulgur, domatesli-pirinc-pilavi, ozbek-pilavi, perde-pilavi, hingel, piruhi, cilbir.

Helper: `/tmp/batch6/` (not in git). After the final 25/25 commit and whole-catalog audit, create `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b6.bundle` from `V5.2-Original-Recipes-b5..V5.2-Original-Recipes-b6`, and `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-all.bundle` containing all six branches (requires `b921872`). Do not commit the bundles. Do not push. Do not merge.

## Checks

Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch6/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`, `V5.2-Original-Recipes-b3.bundle`, `V5.2-Original-Recipes-b4.bundle`, `V5.2-Original-Recipes-b5.bundle`, `V5.2-Original-Recipes-b6.bundle`, `V5.2-Original-Recipes-all.bundle`.
