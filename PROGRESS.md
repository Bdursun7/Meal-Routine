# V5.2 Original Recipes — progress (batch 6 complete)

Updated: 2026-11-30, 13:35 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b6`, stacked on `V5.2-Original-Recipes-b5` @ `0cddeb6`.
Batch 5 tip: `V5.2-Original-Recipes-b5` @ `0cddeb6`. Batch 4 tip: `V5.2-Original-Recipes-b4` @ `a8c5954`. Batch 3 tip: `V5.2-Original-Recipes-b3` @ `981b421`. Batch 2 tip: `V5.2-Original-Recipes-b2` @ `3bae643`. Batch 1 tip: `V5.2-Original-Recipes` @ `7af9dde`. Base: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 6 is the final set of remaining old 4-step MealRoutine originals in catalog order, starting at `ispanakli-gozleme` and ending at `cilbir` (25 recipes). **This tip: 25/25. Batch 6 is complete.** There are no remaining old 4-step originals.

Split: 0 UniTools + 325 MealRoutine originals. `schemaVersion` stays 1.

## Texts rewritten this batch (25 / 25)

ispanakli-gozleme through cilbir. Latest chunk: perde-pilavi, hingel, piruhi, cilbir.

Existing `trDogfoodScore` / `hardIngredientPenalty` kept. Perde pilaf uses “baked”, not “oven”, and keeps baseServings 6 (slow+rice+bake). Hıngel and piruhi keep “dumplings” in the English summary (dumpling+potato). Çılbır keeps baseServings 2 and uses yogurt spelling and the `egg` id.

## Photos this batch (25 / 25)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. Commons or empty photos on rewritten rows were replaced with bundled AI photos.

## Whole-catalog audit (after 25/25)

325 recipes, all `source.provider=mealroutine`. All rows have 5–7 bilingual steps (253 with 5, 71 with 6, 1 with 7). All 325 have `photo.bundle` pointing to an existing JPEG in `MealRoutine/Recipes/Photos/` (author MealRoutine); no remote or Commons URLs remain on catalog rows; no orphan JPEGs (325 files, 325 bundles). All ingredient ids are canonical. `tags == assign_tags(row)` for every row. `totalMinutes = prepMinutes + cookMinutes` for every row. Photos folder size: 57,589,227 bytes (56M). No audit fixes required.

## Bundles

After this final commit, create `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b6.bundle` from `V5.2-Original-Recipes-b5..V5.2-Original-Recipes-b6`, and `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-all.bundle` containing all six branches (requires `b921872`). Do not commit the bundles. Do not push. Do not merge.

Helper: `/tmp/batch6/` (not in git).

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after this chunk and after the whole-catalog audit. Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch6/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`, `V5.2-Original-Recipes-b3.bundle`, `V5.2-Original-Recipes-b4.bundle`, `V5.2-Original-Recipes-b5.bundle`, `V5.2-Original-Recipes-b6.bundle`, `V5.2-Original-Recipes-all.bundle`.
