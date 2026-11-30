# V5.2 Original Recipes — progress (batch 5 complete)

Updated: 2026-11-30, 13:15 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b5`, stacked on `V5.2-Original-Recipes-b4` @ `a8c5954`.
Batch 4 tip: `V5.2-Original-Recipes-b4` @ `a8c5954`. Batch 3 tip: `V5.2-Original-Recipes-b3` @ `981b421`. Batch 2 tip: `V5.2-Original-Recipes-b2` @ `3bae643`. Batch 1 tip: `V5.2-Original-Recipes` @ `7af9dde`. Base: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 5 is the next 60 old 4-step MealRoutine originals in catalog order, starting at `arap-asi` and ending at `gul-boregi`. **This tip: 60/60. Batch 5 is complete.** After those 60, the first remaining old original is `ispanakli-gozleme`. Do not start it in this batch.

Split: 0 UniTools + 325 MealRoutine originals. `schemaVersion` stays 1.

## Texts rewritten this batch (60 / 60)

arap-asi through gul-boregi. Latest chunk: haydari, ezme, atom, patates-salatasi, mevsim-salatasi, peynirli-borek, patatesli-borek, cig-borek, talas-boregi, gul-boregi.

Existing `trDogfoodScore` / `hardIngredientPenalty` kept. Börek pies use “baked”, not “oven”; filo supplies pie+bake. Çiğ börek keeps bread from the slug and fry from `assign_tags` ADD (summary avoids “fried”; dough is flour, not filo). Salads keep “a cold” where the cold tag is wanted. Peynirli, patatesli, talaş and gül keep baseServings 6. Commons photos on haydari, ezme and patates-salatasi were replaced.

## Photos this batch (60 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. Commons or empty photos on rewritten rows were replaced with bundled AI photos.

## Remaining after batch 5

First remaining old original: **`ispanakli-gozleme`**.

Helper: `/tmp/batch5/` (not in git). After this final 60/60 commit, create `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b5.bundle` from `V5.2-Original-Recipes-b4..V5.2-Original-Recipes-b5`. Do not commit the bundle. Do not push. Do not merge.

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after this chunk. Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch5/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`, `V5.2-Original-Recipes-b3.bundle`, `V5.2-Original-Recipes-b4.bundle`, `V5.2-Original-Recipes-b5.bundle`.
